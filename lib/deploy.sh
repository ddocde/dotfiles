#!/usr/bin/env bash

xd_path() {
    local vendor="$DOTFILES_ROOT/vendor/xdotter/xd-x86_64-unknown-linux-musl"
    [[ $DOTFILES_OS == linux && $DOTFILES_ARCH == x86_64 && -x $vendor ]] || {
        die 'xdotter is unavailable for this platform; see docs/xdotter.md'; return 1;
    }
    (cd "$DOTFILES_ROOT/vendor/xdotter" && sha256sum --check --status SHA256SUMS) || {
        die 'vendored xdotter checksum failed'; return 1;
    }
    [[ $($vendor --version) == 'xd 0.5.2' ]] || { die 'vendored xdotter version mismatch'; return 1; }
    printf '%s\n' "$vendor"
}

module_deployment_root() {
    # Skills have a shared, discoverable source tree rather than copied module data.
    if [[ $1 == ai-skills ]]; then printf '%s/.agents\n' "$DOTFILES_ROOT"
    else printf '%s/modules/%s\n' "$DOTFILES_ROOT" "$1"; fi
}

deploy_module() {
    local module=$1 mode=${2:-deploy} config xd directory
    directory=$(module_deployment_root "$module")
    config="$directory/xdotter.toml"
    [[ -f $config ]] || return 0
    xd=$(xd_path) || return 1
    # xdotter 0.5.2 validates its TOML and paths while building a dry-run plan;
    # it does not expose the legacy `validate` subcommand.
    if [[ $mode == undeploy ]]; then
        if (( DRY_RUN )); then
            (cd "$directory" && "$xd" undeploy --dry-run)
        else
            (cd "$directory" && "$xd" undeploy)
        fi
        return $?
    fi
    (cd "$directory" && "$xd" deploy --dry-run) || return 1
    if (( DRY_RUN )); then return 0
    else
        if (( ASSUME_YES )); then _reject_link_conflicts "$module" || return 1; fi
        (cd "$directory" && "$xd" deploy) || return 1
    fi
}

_reject_link_conflicts() {
    local module=$1 source target expanded expected
    while IFS=$'\t' read -r source target; do
        [[ -n $target ]] || continue
        expanded=${target/#\~/$HOME}
        expected="$(module_deployment_root "$module")/$source"
        [[ ! -e $expanded && ! -L $expanded ]] || [[ -L $expanded && $(readlink -f "$expanded") == "$(readlink -f "$expected")" ]] || {
            die "configuration conflict: $expanded (non-interactive mode never overwrites)"; return 1;
        }
    done < <(module_links "$module")
}

module_links() {
    local config
    config="$(module_deployment_root "$1")/xdotter.toml"
    [[ -f $config ]] || return 0
    # Repository manifests use quoted source/target pairs in a single [links] table.
    awk -F '"' '/^\[links\]/ { links=1; next } /^\[/ { links=0 } links && /^"/ { print $2 "\t" $4 }' "$config"
}
