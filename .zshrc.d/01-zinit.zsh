# Load zinit
export ZINIT_HOME="${XDG_DATA_HOME:-${HOME}/.local/share}/zinit"
source "$ZINIT_HOME/zinit.git/zinit.zsh" || return 0
[ -e "$ZPFX/bin" ] || mkdir -p "$ZPFX/bin"
[ -e "$ZPFX/man" ] || mkdir -p "$ZPFX/man"/man{1..9}
[ -e "$ZSH_CACHE_DIR/completions" ] || mkdir -p "$ZSH_CACHE_DIR/completions"
[[ ":$PATH:" != *":$ZPFX/bin:"* ]] && export PATH="$ZPFX/bin:$PATH"

if [[ $OSTYPE = cygwin* ]]; then
    # Git for Windows checks plugins out with CRLF, which zcompile cannot read
    zinit ice id-as cloneopts'--recursive --config core.autocrlf=false'
    zinit light zdharma-continuum/zinit-annex-default-ice
    zinit default-ice -q cloneopts'--recursive --config core.autocrlf=false'

    # Zinit runs every .exe release asset as an NSIS installer (zdharma-continuum/zinit#306). Before a
    # release is installed or updated, wrap ziextract to drop the suffix of a plain program, so the
    # file is kept instead of executed
    zinit_keep_bare_exe() {
        [[ $7 = load && -d ${ZINIT[PLUGINS_DIR]}/${4//\//---} ]] && return 0 # nothing to install
        (( ${+functions[.zinit-setup-plugin-dir]} )) || source "$ZINIT_HOME/zinit.git/zinit-install.zsh"
        [[ $functions[ziextract] = *zinit_ziextract* ]] && return 0 # already wrapped
        functions -c ziextract zinit_ziextract
        ziextract() {
            if [[ $1 = (#i)*.exe && "$(file -b -- $1)" != (#i)*(installer|self-extracting)* ]]; then
                mv -f -- $1 ${1%.*} && set -- ${1%.*} "${@[2,-1]}"
            fi
            zinit_ziextract "$@"
        }
    }
    @zinit-register-hook keep-bare-exe hook:preinit-pre zinit_keep_bare_exe
    @zinit-register-hook keep-bare-exe 'hook:e-!atpull-pre' zinit_keep_bare_exe

    # PowerShell and cmd only run names carrying a PATHEXT suffix; once an atclone or atpull has
    # linked programs into $ZPFX/bin, give every link an .exe suffix too
    zinit_exe_links() {
        local link
        for link in $ZPFX/bin/*(@N); do
            [[ $link != *.exe && $link:A = *.exe ]] && mv -f -- $link $link.exe
        done
        return 0
    }
    @zinit-register-hook exe-links hook:atclone-post zinit_exe_links
    @zinit-register-hook exe-links hook:atpull-post zinit_exe_links
fi

###################
# Native Programs #
###################

# `fzf` fuzzy finder
zinit ice wait lucid from'gh-r' id-as as'completion' bpick"*$(host_os)_$(host_arch go).(zip|tar.gz)" atpull'%atclone' atclone'
    ln -svf $PWD/fzf $ZPFX/bin
    wget https://raw.githubusercontent.com/junegunn/fzf/master/shell/key-bindings.zsh -O key-bindings.zsh
    wget https://raw.githubusercontent.com/junegunn/fzf/master/man/man1/fzf.1 -O fzf.1
    wget https://raw.githubusercontent.com/junegunn/fzf/master/man/man1/fzf-tmux.1 -O fzf-tmux.1
    ln -svf $PWD/fzf.1 $ZPFX/man/man1
    ln -svf $PWD/fzf-tmux.1 $ZPFX/man/man1'
zinit light junegunn/fzf

# `cat` alternative
zinit ice wait lucid from'gh-r' id-as as'completion' bpick"*$(host_triplet)*" mv'bat* release' atpull'%atclone' atclone'
    ln -svf $PWD/release/bat $ZPFX/bin
    ln -svf $PWD/release/bat.1 $ZPFX/man/man1
    bat --completion zsh > _bat'
zinit light sharkdp/bat

# `ls` alternative
zinit ice wait lucid from'gh-r' id-as as'completion' bpick"${${OSTYPE:#darwin*}:+eza*;}man-*;completions-*" atpull'%atclone' atclone'
    if [[ "$OSTYPE" = darwin* ]]; then
        local VERSION=$(ls -d target/man-* | sed "s|.*/man-||")
        local -A ICE=(ver eza-$VERSION)
        .zinit-get-latest-gh-r-url-part cargo-bins cargo-quickinstall
        [ -n "$reply" ] && wget https://github.com/$reply -O eza.tar.gz && tar -xzf eza.tar.gz && rm -f eza.tar.gz && ln -svf $PWD/eza $ZPFX/bin
    else
        ln -svf $PWD/eza $ZPFX/bin
    fi
    for man in $PWD/target/*/*.1; do ln -svf $man $ZPFX/man/man1; done
    for man in $PWD/target/*/*.5; do ln -svf $man $ZPFX/man/man5; done'
zinit light eza-community/eza

# `diff` alternative
zinit ice wait lucid from'gh-r' id-as as'completion' bpick"*$(HOST_LIBC_PREFER_MUSL=x86_64 host_triplet)*" mv'delta* release' atpull'%atclone' atclone'
    ln -svf $PWD/release/delta $ZPFX/bin
    delta --generate-completion zsh > _delta'
zinit light dandavison/delta

# `find` alternative
zinit ice wait lucid from'gh-r' id-as as'completion' bpick"*$(host_triplet)*" mv'fd* release' atpull'%atclone' atclone'
    ln -svf $PWD/release/fd $ZPFX/bin
    ln -svf $PWD/release/fd.1 $ZPFX/man/man1
    fd --gen-completions zsh > _fd'
zinit light sharkdp/fd

# `grep` alternative
zinit ice wait lucid from'gh-r' id-as as'completion' bpick"*$(HOST_LIBC_PREFER_MUSL=x86_64 host_triplet)*" mv'ripgrep* release' atpull'%atclone' atclone'
    ln -svf $PWD/release/rg $ZPFX/bin
    ln -svf $PWD/release/doc/rg.1 $ZPFX/man/man1
    rg --generate=complete-zsh > _rg'
zinit light BurntSushi/ripgrep

# Always use repository managed `jq` to ensure latest features
zinit ice wait lucid from'gh-r' id-as as'null' bpick"*${$(host_os)/darwin/macos}-$(host_arch go)(|.exe)" mv"jq* jq${${(M)OSTYPE:#cygwin*}:+.exe}" atpull'%atclone' atclone'
    chmod +x $PWD/jq
    ln -svf $PWD/jq $ZPFX/bin'
zinit light jqlang/jq

# `yq` yaml cli
zinit ice wait lucid from'gh-r' id-as as'completion' bpick"*$(host_os)_$(host_arch go)(|.zip)" mv"yq* yq${${(M)OSTYPE:#cygwin*}:+.exe}" atpull'%atclone' atclone'
    chmod +x $PWD/yq
    ln -svf $PWD/yq $ZPFX/bin
    yq completion zsh > _yq'
zinit light mikefarah/yq

# `fx` json tui viewer
zinit ice wait lucid from'gh-r' id-as as'completion' bpick"*$(host_os)_$(host_arch go)(|.exe)" mv"fx* fx${${(M)OSTYPE:#cygwin*}:+.exe}" atpull'%atclone' atclone'
    chmod +x $PWD/fx
    ln -svf $PWD/fx $ZPFX/bin
    fx --comp zsh > _fx'
zinit light antonmedv/fx

# `xxd` and `hexdump` alternative
zinit ice wait lucid from'gh-r' id-as as'null' bpick"*$(host_triplet)*" mv'hexyl* release' atpull'%atclone' atclone'
    ln -svf $PWD/release/hexyl $ZPFX/bin
    ln -svf $PWD/release/hexyl.1 $ZPFX/man/man1'
zinit light sharkdp/hexyl

# `du` alternative
zinit ice wait lucid from'gh-r' id-as as'completion' bpick"*$(HOST_TRIPLET_APPLE_USE_INTEL=1 host_triplet)*" mv'dust* release' atpull'%atclone' atclone'
    ln -svf $PWD/release/dust $ZPFX/bin
    wget https://raw.githubusercontent.com/bootandy/dust/master/completions/_dust -O _dust'
zinit light bootandy/dust

# `ps` alternative
zinit ice wait lucid from'gh-r' id-as as'completion' bpick"*$(host_arch gnu)-${$(host_os)/darwin/mac}.(zip|tar.gz)" atpull'%atclone' atclone'
    ln -svf $PWD/procs $ZPFX/bin
    procs --gen-completion-out zsh > _procs'
zinit light dalance/procs

# `top` alternative
zinit ice wait lucid from'gh-r' id-as as'completion' bpick"*$(host_triplet)*" atpull'%atclone' atclone'
    ln -svf $PWD/btm $ZPFX/bin
    ln -svf $PWD/completion/_btm _btm'
zinit light ClementTsang/bottom

# `vivid` colorizes output of commands
zinit ice wait lucid from'gh-r' id-as as'null' bpick"*$(HOST_TRIPLET_APPLE_USE_INTEL=1 host_triplet)*" mv'vivid*/vivid vivid' atpull'%atclone' atclone'
    ln -svf $PWD/vivid $ZPFX/bin
    ./vivid generate one-dark > ls-colors-one-dark.tmp && mv -f ls-colors-one-dark.tmp ls-colors-one-dark'
zinit load sharkdp/vivid

# `gh` github cli
zinit ice wait lucid from'gh-r' id-as'gh' as'completion' bpick"*${$(host_os)/darwin/macOS}_$(host_arch go).(zip|tar.gz)" ${${OSTYPE:#cygwin*}:+mv'gh* release'} atpull'%atclone' atclone'
    [[ $OSTYPE = cygwin* ]] && { mkdir release && mv bin LICENSE release; } # Windows zip has no top-level directory
    ln -svf $PWD/release/bin/gh $ZPFX/bin
    [[ -d release/share ]] && ln -svf $PWD/release/share/man/man1/* $ZPFX/man/man1 # Windows zip has no man pages
    gh completion -s zsh > _gh'
zinit light cli/cli

# `git` tui
zinit ice wait lucid from'gh-r' id-as as'null' bpick"*$(host_os)_$(host_arch apple).(zip|tar.gz)" atpull'%atclone' atclone'
    ln -svf $PWD/lazygit $ZPFX/bin'
zinit light jesseduffield/lazygit

###################
# Python Programs #
###################

# Python venv manager
zinit ice wait lucid from'gh-r' id-as as'completion' bpick"*$(host_triplet)*" ${${OSTYPE:#cygwin*}:+mv'uv* release'} atpull'%atclone' atclone'
    [[ $OSTYPE = cygwin* ]] && { mkdir release && mv uv* release; } # Windows zip has no top-level directory
    ln -svf $PWD/release/uv $ZPFX/bin
    ln -svf $PWD/release/uvx $ZPFX/bin
    uv generate-shell-completion zsh > _uv
    local receipt_dir=${XDG_CONFIG_HOME:-$HOME/.config}/uv uv_version=$($PWD/release/uv --version | cut -d" " -f2) install_prefix=$PWD/release
    [[ $OSTYPE = cygwin* ]] && install_prefix=$(cygpath -m $install_prefix) # uv is a Windows program and matches the prefix against its own path
    mkdir -p $receipt_dir
    {
        printf "{\"binaries\":[\"uv\",\"uvx\"],\"binary_aliases\":{},\"cdylibs\":[],\"cstaticlibs\":[],"
        printf "\"install_layout\":\"flat\",\"install_prefix\":\"%s\",\"modify_path\":false," $install_prefix
        printf "\"provider\":{\"source\":\"cargo-dist\",\"version\":\"%s\"}," $uv_version
        printf "\"source\":{\"app_name\":\"uv\",\"name\":\"uv\",\"owner\":\"astral-sh\",\"release_type\":\"github\"},"
        printf "\"version\":\"%s\"}\n" $uv_version
    } > $receipt_dir/uv-receipt.json'
zinit light astral-sh/uv

# Zinit wide venv at "$ZINIT_HOME/plugins/python"
# Use zinit managed python, to keep available across host machines and devcontainers
# Exported to the back of PATH, provided if any other python is not available
zinit ice wait lucid id-as'python' as'null' atload'export PATH=$PATH:$(zi run python pwd)/bin' run-atpull atpull'%atclone' atclone'rm -f *.md
    uv python install --reinstall 3.13
    uv venv --prompt zinit --python 3.13 --python-preference only-managed --seed --allow-existing $PWD'
zinit light zdharma-continuum/null

###################
# NodeJS Programs #
###################

# Multi language version manager (NodeJS, Ruby, etc.)
zinit ice from'gh-r' id-as as'completion' bpick"*${$(host_os)/darwin/macos}-$(host_arch msft)*.(zip|tar.gz)" mv'' atpull'%atclone' atclone'
    chmod +x $PWD/mise/bin/mise
    ln -svfn $PWD/mise/bin/mise $ZPFX/bin/mise
    $PWD/mise/bin/mise completion zsh > _mise'
zinit light jdx/mise

# Zinit managed nodejs at "$ZINIT_HOME/plugins/node"
zinit ice id-as'node' as'null' atload'export PATH=$PATH:$(zi run node pwd)/bin' run-atpull atpull'%atclone' atclone'rm -f *.md
    mv $PWD $ZINIT_HOME/plugins/mise-tmp
    MISE_NODE_COREPACK=true MISE_GPG_VERIFY=false mise install-into node@latest $ZINIT_HOME/plugins/node
    mv -nv $ZINIT_HOME/plugins/mise-tmp/.* $PWD
    mv -nv $ZINIT_HOME/plugins/mise-tmp/bin/*(N) $PWD/bin 2>/dev/null
    mv -nv $ZINIT_HOME/plugins/mise-tmp/lib/node_modules/*(N) $PWD/lib/node_modules 2>/dev/null
    rm -rf $ZINIT_HOME/plugins/mise-tmp'
zinit light zdharma-continuum/null

###############
# Completions #
###############

zinit ice wait lucid id-as as'completion' blockf
zinit light zsh-users/zsh-completions

function zinit_snippet_completion_from_stdin() {
    local command=$1
    local completion_cmdline=$2
    local atpull="${ZINIT[SNIPPETS_DIR]}/_$command/._zinit/atpull"
    [[ -f "$atpull" && "$(<$atpull)" = '!%atclone' ]] && print -r -- '%atclone' >! "$atpull"
    zinit ice wait lucid id-as"_$command" as'completion' blockf atpull'%atclone' atclone"
        { $completion_cmdline } > _$command"
    zinit snippet /dev/null
}

for command in kubectl helm kind; do
    command -v $command &> /dev/null && zinit_snippet_completion_from_stdin $command "$command completion zsh"
done
unset command

if command -v docker &> /dev/null; then
    zinit_snippet_completion_from_stdin docker 'docker completion zsh || curl -sSL https://raw.githubusercontent.com/docker/cli/master/contrib/completion/zsh/_docker'
fi

if command -v docker-compose &> /dev/null; then
    zinit ice wait lucid id-as as'completion' blockf
    zinit snippet https://github.com/docker/compose/blob/1.29.2/contrib/completion/zsh/_docker-compose # Last version that has the completion script
fi

if command -v brew &> /dev/null; then
    zinit ice wait lucid id-as as'completion' blockf
    zinit snippet $(brew --prefix)/share/zsh/site-functions/_brew
fi

if command -v poetry &> /dev/null; then
    zinit_snippet_completion_from_stdin poetry "poetry completions zsh | head -n -1"
fi

if command -v bazel &> /dev/null; then
    zinit ice wait lucid id-as as'completion' blockf
    zinit snippet https://github.com/bazelbuild/bazel/blob/master/scripts/zsh_completion/_bazel
fi

for completion in $SHELL_RC_HOME/vendors/completions/_*; do
    if [ -r "$completion" ] && command -v ${${completion:t}#_} &> /dev/null; then
        zinit ice wait lucid id-as as'completion' blockf
        zinit snippet "$completion"
    fi
done
unset completion

if command -v alacritty &> /dev/null; then # Terminal gui
    zinit ice wait lucid id-as as'completion' blockf atpull'%atclone' atclone'
        wget https://github.com/alacritty/alacritty/releases/latest/download/alacritty.1.gz -O alacritty.1.gz
        wget https://github.com/alacritty/alacritty/releases/latest/download/alacritty-msg.1.gz -O alacritty-message.1.gz
        wget https://github.com/alacritty/alacritty/releases/latest/download/Alacritty.desktop -O Alacritty.desktop
        wget https://github.com/alacritty/alacritty/releases/latest/download/Alacritty.svg -O Alacritty.svg
        mkdir -p $HOME/.local/share/applications $HOME/.local/share/icons/hicolor/scalable/apps
        ln -svf $PWD/alacritty.1.gz $ZPFX/man/man1
        ln -svf $PWD/alacritty-message.1.gz $ZPFX/man/man1
        ln -svf $PWD/Alacritty.desktop $HOME/.local/share/applications
        ln -svf $PWD/Alacritty.svg $HOME/.local/share/icons/hicolor/scalable/apps'
    zinit snippet https://github.com/alacritty/alacritty/blob/master/extra/completions/_alacritty
fi

###########
# Plugins #
###########

zinit ice wait lucid id-as
zinit light zsh-users/zsh-history-substring-search

zinit ice wait lucid id-as
zinit light agkozak/zsh-z

zinit ice wait lucid id-as
zinit light reegnz/jq-zsh-plugin

zinit ice wait lucid id-as atpull'%atclone' atclone'ln -svf $PWD/bin/git-forgit $ZPFX/bin' atinit'export FORGIT_NO_ALIASES=1'
zinit light wfxr/forgit

zinit ice wait lucid id-as as'null' atload'export PATH=$PATH:$(zi run git-open pwd)'
zinit light paulirish/git-open

zinit ice wait lucid id-as as'null' atpull'%atclone' atclone'chmod +x $PWD/git-recall && ln -svf $PWD/git-recall $ZPFX/bin'
zinit light Fakerr/git-recall

# Put compinit after all completions plugin && before fzf-tab and syntax highlighting plugin
# fzf-tab needs to be loaded after compinit, but before plugins which will wrap widgets, such as zsh-autosuggestions or fast-syntax-highlighting
zinit ice wait lucid id-as atinit'zpcompinit; zpcdreplay'
zinit light Aloxaf/fzf-tab

zinit ice wait lucid id-as
zinit light zdharma-continuum/fast-syntax-highlighting

zinit ice wait lucid id-as atload'_zsh_autosuggest_start'
zinit light zsh-users/zsh-autosuggestions

# Plugins using `compdef` need to run after `compinit`
zinit ice from'gh-r' wait lucid id-as as'null' has'bat' atpull'%atclone' atclone'
    for sh in $PWD/bin/*; do ln -svf $sh $ZPFX/bin; done
    for sh in $PWD/man/*; do ln -svf $sh $ZPFX/man/man1; done' atload'
    compdef _man batman
    compdef _rg ripgrep batgrep
    compdef _delta batdiff'
zinit light eth-p/bat-extras
