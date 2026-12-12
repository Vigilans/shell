autoload -U colors
colors

# Colored ls
if [[ -s $ZINIT_HOME/plugins/vivid/ls-colors-one-dark ]]; then
    export LS_COLORS="$(<"$ZINIT_HOME/plugins/vivid/ls-colors-one-dark")"
elif vivid_colors=$(command vivid generate one-dark 2>/dev/null); then
    export LS_COLORS="$vivid_colors"
elif [ -z "$LS_COLORS" ]; then
    eval $(dircolors)
fi
unset vivid_colors

# colored GCC warnings and errors
if [ -z "$GCC_COLORS" ]; then
    export GCC_COLORS='error=01;31:warning=01;35:note=01;36:caret=01;32:locus=01:quote=01'
fi
