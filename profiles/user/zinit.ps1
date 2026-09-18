# Programs that zinit installed for zsh, ahead of the WinGet and ~/.local/bin copies of jq, rg and uv
$ZINIT_HOME = "$(if ($env:XDG_DATA_HOME) { $env:XDG_DATA_HOME } else { "$HOME\.local\share" })\zinit"
if (Test-Path "$ZINIT_HOME\polaris\bin") {
    path_prepend "$ZINIT_HOME\polaris\bin"
}
