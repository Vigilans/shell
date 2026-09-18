# profile.ps1: setup script for the Windows environment variables, run by bootstrap.sh on install and upgrade.
#
# profile.sh builds the environment inside each new shell. On Windows the parent of every process is the
# registry, so the profiles here write the registry once and everything started afterwards inherits it.
# pwsh does not run this file at startup; its startup file is dotfiles/profile.ps1.
#
# The directory sets the scope: profiles/system writes the Machine scope (HKLM, needs an elevated pwsh),
# profiles/user and profiles/local write the User scope. Profile scripts call env_set, env_remove,
# path_prepend, path_append and path_remove, which take the scope from where the script lives.
#
# Profile scripts are migrations: idempotent and safe to rerun on every machine. Removing a variable or a
# PATH entry is a change like any other: replace the line that set it with one that removes it, and drop
# that line once every machine has run it.

function env_set($name, $value) {
    [Environment]::SetEnvironmentVariable($name, $value, $SHELL_PROFILE_SCOPE)
}
function env_remove($name) {
    [Environment]::SetEnvironmentVariable($name, $null, $SHELL_PROFILE_SCOPE)
}

# PATH entries as stored, %VAR% references left unexpanded; written back with the stored value kind.
# [Environment]::SetEnvironmentVariable is not used for PATH: it stores the expanded value as REG_SZ
function env_key {
    switch ($SHELL_PROFILE_SCOPE) {
        User    { [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true) }
        Machine { [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey('SYSTEM\CurrentControlSet\Control\Session Manager\Environment', $true) }
    }
}
function path_entries {
    $key = env_key
    try { @($key.GetValue('Path', '', 'DoNotExpandEnvironmentNames') -split ';' | Where-Object { $_ }) }
    finally { $key.Dispose() }
}
function path_save([string[]]$entries) {
    $key = env_key
    try {
        $kind = if ('Path' -in $key.GetValueNames()) { $key.GetValueKind('Path') } else { 'ExpandString' }
        $key.SetValue('Path', ($entries -join ';'), $kind)
    } finally { $key.Dispose() }
    $script:PathChanged = $true
}
function path_prepend($entry) {
    $entries = path_entries
    if ($entry.TrimEnd('\') -notin $entries.TrimEnd('\')) { path_save (@($entry) + $entries) }
}
function path_append($entry) {
    $entries = path_entries
    if ($entry.TrimEnd('\') -notin $entries.TrimEnd('\')) { path_save ($entries + $entry) }
}
function path_remove($entry) {
    $entries = path_entries
    $kept = @($entries | Where-Object { $_.TrimEnd('\') -ne $entry.TrimEnd('\') })
    if ($kept.Count -ne $entries.Count) { path_save $kept }
}

# Load local, system and user profile directories in the profile.sh order
$PathChanged = $false
$SHELL_PROFILE_HOME = "$PSScriptRoot\profiles"
foreach ($dir in 'local', 'system', 'user') {
    $SHELL_PROFILE_SCOPE = if ($dir -eq 'system') { 'Machine' } else { 'User' }
    foreach ($script in Get-ChildItem "$SHELL_PROFILE_HOME\$dir\*.ps1" -ErrorAction SilentlyContinue | Sort-Object Name) {
        . $script.FullName
    }
}

# Explorer and the terminals it starts pick the change up on WM_SETTINGCHANGE; SetEnvironmentVariable
# broadcasts it itself, a PATH written through the registry key does not
if ($PathChanged) {
    Add-Type -Namespace Win32 -Name User32 -MemberDefinition '[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr SendMessageTimeout(IntPtr hWnd, uint Msg, UIntPtr wParam, string lParam, uint fuFlags, uint uTimeout, out UIntPtr lpdwResult);'
    $result = [UIntPtr]::Zero
    [void][Win32.User32]::SendMessageTimeout([IntPtr]0xFFFF, 0x001A, [UIntPtr]::Zero, 'Environment', 2, 5000, [ref]$result) # HWND_BROADCAST, WM_SETTINGCHANGE, SMTO_ABORTIFHUNG
}
