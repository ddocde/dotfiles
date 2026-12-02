#!/usr/bin/env bash

repo_revision() {
    local name=$1 default=$2 override=''
    if [[ -f $DOTFILES_STATE_DIR/repo-overrides.tsv ]]; then
        override=$(awk -F '\t' -v name="$name" '$1==name {value=$2} END {print value}' "$DOTFILES_STATE_DIR/repo-overrides.tsv")
    fi
    if [[ $override =~ ^[0-9a-f]{40}$ ]]; then printf '%s\n' "$override"; else printf '%s\n' "$default"; fi
}

repos_action() {
    local action=$1 revision commit name directory url actual old record path policy schedule candidate ref
    case $action in status|plan|sync|update) ;; rollback) [[ -n ${REPO_FILTER:-} ]] || { die 'rollback requires --repo NAME'; return 1; } ;;
        schedule-on|schedule-off|schedule-status) repos_schedule "$action"; return $? ;; *) die 'unknown repos action'; return 1;; esac
    load_repositories || return 1
    for record in "${REPOSITORY_RECORDS[@]}"; do
        IFS='|' read -r name url path revision commit policy schedule <<< "$record"
        [[ -z ${REPO_FILTER:-} || $REPO_FILTER == "$name" ]] || continue
        [[ ${REPO_SCHEDULED:-0} == 0 || $schedule == auto ]] || continue
        directory="$DOTFILES_DATA_DIR/$path"
        # Automatic updates never install missing clones or resurrect removed tools.
        if [[ ${REPO_SCHEDULED:-0} == 1 && ! -d $directory/.git ]]; then continue; fi
        if [[ $action == status ]]; then
            if [[ -d $directory/.git ]]; then
                actual=$(git -C "$directory" rev-parse HEAD) || return 1
                if [[ -n $(git -C "$directory" status --porcelain) ]]; then
                    printf '%s\t%s\tmodified\n' "$name" "$actual"
                else printf '%s\t%s\tclean\n' "$name" "$actual"; fi
            else printf '%s\tmissing\n' "$name"; fi
            continue
        fi
        if (( DRY_RUN )); then log_info "dry-run: $action managed repository $name ($policy)"; continue; fi
        if [[ $action == sync ]]; then
            actual=$(repo_revision "$name" "$commit")
            [[ $actual == "$commit" ]] || revision=$actual
            git_checkout_verified "$url" "$revision" "$actual" "$directory" || return 1
            record_version "repositories/$name" "$actual" || return 1
            continue
        fi
        repository_clean "$directory" || return 1
        old=$(git -C "$directory" rev-parse HEAD) || return 1
        if [[ $action == rollback ]]; then
            actual=$(git -C "$directory" rev-parse --verify refs/dotfiles/previous) || { die "$name has no retained rollback commit"; return 1; }
        else
            ref=HEAD
            case $policy in pinned) ref=$commit ;; branch:*) ref="refs/heads/${policy#branch:}" ;; esac
            actual=''
            while IFS= read -r candidate; do
                if [[ $action == plan ]]; then
                    if [[ $policy == pinned ]]; then actual=$commit; break; fi
                    actual=$(timeout --kill-after=10 90 git ls-remote "$candidate" "$ref" | awk 'NR==1 {print $1}') || actual=''
                    [[ $actual =~ ^[0-9a-f]{40}$ ]] && break
                elif timeout --kill-after=10 90 git -C "$directory" fetch --depth 1 "$candidate" "$ref"; then
                    actual=$(git -C "$directory" rev-parse FETCH_HEAD) || return 1
                    break
                fi
            done < <(_github_candidates "$url")
        fi
        [[ $actual =~ ^[0-9a-f]{40}$ ]] || { die "$name upstream resolution failed"; return 1; }
        printf '%s\t%s\t%s\t%s\n' "$name" "$old" "$actual" "$action"
        [[ $action != plan ]] || continue
        # Recheck after a potentially long fetch before switching files.
        repository_clean "$directory" || return 1
        [[ $(git -C "$directory" rev-parse HEAD) == "$old" ]] || { die "$name changed during update"; return 1; }
        if [[ $actual != "$old" ]]; then
            git -C "$directory" update-ref refs/dotfiles/previous "$old" || return 1
            git -C "$directory" checkout --detach "$actual" || return 1
        fi
        repository_save_override "$name" "$actual" || return 1
        log_info "$name $action completed at $actual"
    done
}
