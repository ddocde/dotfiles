#!/usr/bin/env bash
set -Eeuo pipefail
[[ ${DOTFILES_DOCKER_TEST:-0} == 1 && -f /.dockerenv ]] || exit 2
ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
export HOME="$fixture/home" XDG_CONFIG_HOME="$fixture/home/.config" XDG_DATA_HOME="$fixture/home/.local/share"
export XDG_STATE_HOME="$fixture/home/.local/state" XDG_CACHE_HOME="$fixture/home/.cache"
export TEST_LOCAL_UPSTREAM="$fixture/upstream"
mkdir -p "$HOME" "$fixture/bin" "$XDG_DATA_HOME/dotfiles/zsh-plugins"
git init -q "$TEST_LOCAL_UPSTREAM"
git -C "$TEST_LOCAL_UPSTREAM" -c user.name=Test -c user.email=test@example.invalid commit --allow-empty -qm first
original=$(git -C "$TEST_LOCAL_UPSTREAM" rev-parse HEAD)
for plugin in zsh-completions zsh-autosuggestions fast-syntax-highlighting fzf-tab; do
    git clone -q "$TEST_LOCAL_UPSTREAM" "$XDG_DATA_HOME/dotfiles/zsh-plugins/$plugin"
done
git -C "$TEST_LOCAL_UPSTREAM" -c user.name=Test -c user.email=test@example.invalid commit --allow-empty -qm second
expected=$(git -C "$TEST_LOCAL_UPSTREAM" rev-parse HEAD)
# Keep all Git operations local, using real Git with a controlled transport.
cat > "$fixture/bin/git" <<'MOCK'
#!/usr/bin/env bash
set -e
arguments=()
for argument in "$@"; do
    case $argument in https://*) argument=$TEST_LOCAL_UPSTREAM ;; esac
    arguments+=("$argument")
done
if [[ " $* " == *' fetch '* && -n ${TEST_FETCH_GATE:-} ]]; then
    for ((i=0; i<200; i++)); do [[ -f $TEST_FETCH_GATE ]] && break; sleep 0.05; done
    [[ -f $TEST_FETCH_GATE ]] || exit 99
fi
exec /usr/bin/git "${arguments[@]}"
MOCK
chmod +x "$fixture/bin/git"
export PATH="$fixture/bin:$PATH"
cd "$ROOT"
./setup.sh module deploy bash --yes
./setup.sh module deploy zsh --yes
./setup.sh repos schedule-on --yes --network official
state="$XDG_STATE_HOME/dotfiles"
wait_for_stamp() {
    local i
    for ((i=0; i<200; i++)); do [[ -s $state/repos-auto-success ]] && return; sleep 0.05; done
    return 1
}
for shell in bash zsh; do
    rm -f "$state/repos-auto-success" "$state/repos-auto-attempt"
    "$shell" -ic 'printf "prompt-ready\n"' > "$fixture/$shell.stdout" 2> "$fixture/$shell.stderr"
    grep -q prompt-ready "$fixture/$shell.stdout"
    wait_for_stamp
    [[ $(git -C "$XDG_DATA_HOME/dotfiles/zsh-plugins/fzf-tab" rev-parse HEAD) == "$original" || $shell == zsh ]]
    echo 1 > "$state/repos-auto-success"
    export TEST_FETCH_GATE="$fixture/$shell.allow-fetch"
    timeout 3 "$shell" -ic 'printf "prompt-ready\n"' >> "$fixture/$shell.stdout" 2>> "$fixture/$shell.stderr"
    # The interactive process has exited while the updater still waits for Git.
    [[ $(cat "$state/repos-auto-success") == 1 ]]
    touch "$TEST_FETCH_GATE"
    for ((i=0; i<200; i++)); do
        [[ $(cat "$state/repos-auto-success") != 1 ]] && break
        sleep 0.05
    done
    [[ $(cat "$state/repos-auto-success") != 1 ]]
    [[ $(git -C "$XDG_DATA_HOME/dotfiles/zsh-plugins/fzf-tab" rev-parse HEAD) == "$expected" ]]
    unset TEST_FETCH_GATE
done
# Persistent disable prevents work even when the update interval has elapsed.
./setup.sh repos schedule-off --yes
echo 1 > "$state/repos-auto-success"
bash -ic ':' >/dev/null 2>&1
zsh -ic ':' >/dev/null 2>&1
sleep 0.5
[[ $(cat "$state/repos-auto-success") == 1 ]]
echo 'real Bash/Zsh startup: baseline, due background update, repeated startup and disable passed (local Git transport)'
