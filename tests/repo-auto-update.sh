#!/usr/bin/env bash
set -Eeuo pipefail
ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
export HOME="$fixture/home" XDG_CONFIG_HOME="$fixture/home/.config" XDG_DATA_HOME="$fixture/home/.local/share"
export XDG_STATE_HOME="$fixture/home/.local/state" XDG_CACHE_HOME="$fixture/home/.cache"
unset DOTFILES_AUTO_UPDATE REPO_INTERVAL
for library in logging common state network repository-manifest repos repo-auto-update; do
    # shellcheck source=/dev/null
    source "$ROOT/lib/$library.sh"
done
DOTFILES_ROOT="$fixture/project"
mkdir -p "$DOTFILES_ROOT/modules/zsh-plugins" "$DOTFILES_DATA_DIR/zsh-plugins"
upstream="$fixture/upstream"
git init -q "$upstream"
git -C "$upstream" -c user.name=Test -c user.email=test@example.invalid commit --allow-empty -qm first
original=$(git -C "$upstream" rev-parse HEAD)
git clone -q "$upstream" "$DOTFILES_DATA_DIR/zsh-plugins/plugin"
git -C "$upstream" -c user.name=Test -c user.email=test@example.invalid commit --allow-empty -qm second
expected=$(git -C "$upstream" rev-parse HEAD)
printf 'example/plugin|v1|%s\nexample/missing|v1|%s\n' "$original" "$original" > "$DOTFILES_ROOT/modules/zsh-plugins/repositories.list"
mock_clock=10000000
date() { if [[ ${1:-} == +%s ]]; then printf '%s\n' "$mock_clock"; else command date "$@"; fi; }
load_network_mode() { NETWORK_MODE=official; }
remote=$upstream
_github_candidates() { echo fetch >> "$fixture/fetches"; sleep 0.2; printf '%s\n' "$remote"; }
DRY_RUN=1
repos_auto_check
[[ ! -e $DOTFILES_STATE_DIR ]]
DRY_RUN=0
repos_auto_check
[[ ! -e $fixture/fetches && $(cat "$DOTFILES_STATE_DIR/repos-auto-success") == "$mock_clock" ]]
mock_clock=$((mock_clock + 604799))
repos_auto_check
[[ ! -e $fixture/fetches ]]
mock_clock=$((mock_clock + 1))
repos_auto_check & first=$!
repos_auto_check & second=$!
wait "$first"
wait "$second"
[[ $(wc -l < "$fixture/fetches") == 1 ]]
[[ $(git -C "$DOTFILES_DATA_DIR/zsh-plugins/plugin" rev-parse HEAD) == "$expected" ]]
[[ ! -e $DOTFILES_DATA_DIR/zsh-plugins/missing ]]
# Dirty repositories fail safely and a new terminal respects the retry cooldown.
touch "$DOTFILES_DATA_DIR/zsh-plugins/plugin/personal"
mock_clock=$((mock_clock + 604800))
if repos_auto_check; then exit 1; fi
grep -q 'terminal auto-update failed' "$DOTFILES_STATE_DIR/failures.tsv"
mock_clock=$((mock_clock + 60))
repos_auto_check
[[ $(wc -l < "$fixture/fetches") == 1 ]]
rm "$DOTFILES_DATA_DIR/zsh-plugins/plugin/personal"
mock_clock=$((mock_clock + 3540))
remote="$fixture/offline"
if repos_auto_check; then exit 1; fi
[[ $(git -C "$DOTFILES_DATA_DIR/zsh-plugins/plugin" rev-parse HEAD) == "$expected" ]]
[[ $(wc -l < "$fixture/fetches") == 2 ]]
remote=$upstream
mock_clock=$((mock_clock + 3600))
acquire_run_lock
repos_auto_check
[[ $(wc -l < "$fixture/fetches") == 2 ]]
release_run_lock
repos_auto_check
[[ $(wc -l < "$fixture/fetches") == 3 ]]
# Persistent disable and local Shell opt-out both prevent work.
systemctl() { return 99; }
repos_schedule schedule-off
mock_clock=$((mock_clock + 604800))
repos_auto_check
[[ $(wc -l < "$fixture/fetches") == 3 ]]
REPO_INTERVAL=daily
repos_schedule schedule-on
DOTFILES_AUTO_UPDATE=0 repos_auto_check
[[ $(wc -l < "$fixture/fetches") == 3 ]]
repos_auto_check
[[ $(wc -l < "$fixture/fetches") == 4 ]]
# Unsafe config text is ignored, never sourced as shell code.
# shellcheck disable=SC2016
printf 'enabled=$(touch %s)\n' "$fixture/executed" > "$DOTFILES_CONFIG_DIR/repo-auto-update.conf"
repo_auto_settings
[[ ! -e $fixture/executed && $REPO_AUTO_ENABLED == 1 ]]
echo 'terminal auto-update: intervals, concurrency, offline/dirty recovery, opt-out and lock protection passed'
