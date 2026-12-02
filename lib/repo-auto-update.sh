#!/usr/bin/env bash

repo_auto_settings() {
    REPO_AUTO_ENABLED=1
    REPO_AUTO_INTERVAL=weekly
    local key value file="$DOTFILES_CONFIG_DIR/repo-auto-update.conf"
    if [[ -r $file ]]; then
        while IFS='=' read -r key value; do
            case "$key=$value" in
                enabled=0|enabled=1) REPO_AUTO_ENABLED=$value ;;
                interval=daily|interval=weekly|interval=monthly) REPO_AUTO_INTERVAL=$value ;;
            esac
        done < "$file"
    fi
    [[ ${DOTFILES_AUTO_UPDATE:-1} != 0 ]] || REPO_AUTO_ENABLED=0
    case $REPO_AUTO_INTERVAL in
        daily) REPO_AUTO_SECONDS=86400 ;;
        weekly) REPO_AUTO_SECONDS=604800 ;;
        monthly) REPO_AUTO_SECONDS=2592000 ;;
    esac
}

repo_auto_timestamp() {
    local value=0
    [[ ! -r $1 ]] || IFS= read -r value < "$1" || true
    [[ $value =~ ^[0-9]{1,12}$ ]] || value=0
    printf '%s\n' "$((10#$value))"
}

repo_auto_write() {
    local file=$1 value=$2 temporary
    temporary=$(mktemp "$DOTFILES_STATE_DIR/.repo-auto.XXXXXX") || return 1
    printf '%s\n' "$value" > "$temporary" || return 1
    mv -f -- "$temporary" "$file"
}

repos_schedule() (
    local action=$1
    [[ -z ${REPO_FILTER:-} ]] || { die 'schedule applies to auto entries; select them in the manifest'; return 1; }
    repo_auto_settings
    if [[ $action == schedule-status ]]; then
        printf 'Terminal auto-update: %s\nInterval: %s\n' "$REPO_AUTO_ENABLED" "$REPO_AUTO_INTERVAL"
        printf 'Last success/baseline: %s\nLast attempt: %s\nLog: %s/repos-auto-update.log\n' \
            "$(repo_auto_timestamp "$DOTFILES_STATE_DIR/repos-auto-success")" \
            "$(repo_auto_timestamp "$DOTFILES_STATE_DIR/repos-auto-attempt")" "$DOTFILES_STATE_DIR"
        return 0
    fi
    case ${REPO_INTERVAL:-weekly} in daily|weekly|monthly) ;; *) die 'interval must be daily, weekly or monthly'; return 1;; esac
    if (( DRY_RUN )); then log_info "dry-run: $action terminal managed repository updates"; return 0; fi
    umask 077
    mkdir -p -- "$DOTFILES_CONFIG_DIR"
    local enabled=1 temporary
    [[ $action != schedule-off ]] || enabled=0
    temporary=$(mktemp "$DOTFILES_CONFIG_DIR/.repo-auto.XXXXXX") || return 1
    printf 'enabled=%s\ninterval=%s\n' "$enabled" "${REPO_INTERVAL:-$REPO_AUTO_INTERVAL}" > "$temporary"
    mv -f -- "$temporary" "$DOTFILES_CONFIG_DIR/repo-auto-update.conf"
    log_info "terminal repository auto-update enabled=$enabled (no systemd required)"
)

repos_auto_check() (
    # A separate process started by interactive shells: never waits for a lock.
    repo_auto_settings
    (( REPO_AUTO_ENABLED )) || return 0
    if (( DRY_RUN )); then log_info 'dry-run: check terminal repository update interval'; return 0; fi
    local now success attempt interval=$REPO_AUTO_SECONDS record name url path revision commit policy schedule found=0 rc=0
    now=$(date +%s)
    success=$(repo_auto_timestamp "$DOTFILES_STATE_DIR/repos-auto-success")
    attempt=$(repo_auto_timestamp "$DOTFILES_STATE_DIR/repos-auto-attempt")
    # Clock rollback starts a new interval instead of causing repeated updates.
    if (( success > 0 && now >= success && now - success < interval )); then return 0; fi
    if (( attempt > 0 && now >= attempt && now - attempt < 3600 )); then return 0; fi
    umask 077
    mkdir -p -- "$DOTFILES_STATE_DIR"
    acquire_run_lock 2>/dev/null || return 0
    # Another terminal may have finished between our first check and the lock.
    success=$(repo_auto_timestamp "$DOTFILES_STATE_DIR/repos-auto-success")
    attempt=$(repo_auto_timestamp "$DOTFILES_STATE_DIR/repos-auto-attempt")
    if (( success == 0 || now < success || now < attempt )); then
        repo_auto_write "$DOTFILES_STATE_DIR/repos-auto-success" "$now"
        return
    fi
    (( now - success >= interval && (attempt == 0 || now - attempt >= 3600) )) || return 0
    load_repositories || return 1
    for record in "${REPOSITORY_RECORDS[@]}"; do
        IFS='|' read -r name url path revision commit policy schedule <<< "$record"
        if [[ $schedule == auto && -d $DOTFILES_DATA_DIR/$path/.git ]]; then found=1; break; fi
    done
    (( found )) || return 0
    state_init
    repo_auto_write "$DOTFILES_STATE_DIR/repos-auto-attempt" "$now" || return 1
    # Keep the most recent attempt only; failure summaries remain in failures.tsv.
    {
        log_info 'terminal repository update started'
        if load_network_mode; then
            REPO_SCHEDULED=1 repos_action update || rc=$?
        else rc=$?; fi
        record_run repositories terminal-auto "$rc"
        if (( rc == 0 )); then
            repo_auto_write "$DOTFILES_STATE_DIR/repos-auto-success" "$(date +%s)"
            log_info 'terminal repository update completed'
        else
            record_failure repositories "terminal auto-update failed (exit $rc); inspect repos-auto-update.log; retry after one hour"
            log_error "terminal repository update failed (exit $rc)"
        fi
    } > "$DOTFILES_STATE_DIR/repos-auto-update.log" 2>&1
    return "$rc"
)
