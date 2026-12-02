# Shared Bash/Zsh hook. Only local checks run before the prompt returns.
dotfiles_auto_update() {
    [[ ${DOTFILES_AUTO_UPDATE:-1} != 0 ]] || return 0
    command -v nohup >/dev/null 2>&1 || return 0
    local source_path root
    source_path=$(readlink -f -- "${XDG_CONFIG_HOME:-$HOME/.config}/shell/auto-update.sh" 2>/dev/null) || return 0
    root=${source_path%/modules/shell-common/config/auto-update.sh}
    [[ $root != "$source_path" && -r $root/setup.sh ]] || return 0
    # The subshell keeps background-job notices out of the interactive shell.
    (nohup bash "$root/setup.sh" repos auto-check --yes </dev/null >/dev/null 2>&1 &)
    return 0
}
