#!/usr/bin/env bash
set -Eeuo pipefail
ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
for library in logging common network; do
    # shellcheck source=/dev/null
    source "$ROOT/lib/$library.sh"
done
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
export TEST_NPM_CHILD="$fixture/child.sh" TEST_ORPHAN_MARKER="$fixture/orphan"
export TEST_NPM_PARENT="$fixture/parent.sh"
cat > "$TEST_NPM_CHILD" <<'EOF'
#!/usr/bin/env bash
trap '' TERM
sleep 1
touch "$TEST_ORPHAN_MARKER"
EOF
cat > "$TEST_NPM_PARENT" <<'EOF'
#!/usr/bin/env bash
# mise can exit on TERM while npm continues asynchronous cleanup.
trap 'exit 143' TERM
bash "$TEST_NPM_CHILD" &
wait "$!"
EOF
export TEST_NPM_COMMAND="$TEST_NPM_CHILD"
npm_install_checked() { bash "$TEST_NPM_COMMAND"; }
export -f npm_install_checked
# Exercise the real npm wrapper and source fallback with shortened deadlines.
timeout() { shift 2; command timeout --kill-after=0.1 0.1 "$@"; }
NETWORK_MODE=china
NPM_REGISTRY=https://registry.npmmirror.com
if npm_install_global @openai/codex@latest; then exit 1; fi
sleep 1.1
test ! -e "$TEST_ORPHAN_MARKER"
# Unlike a directly waited child, an exiting launcher must not let the wrapper
# return and cancel GNU timeout's pending group KILL.
TEST_NPM_COMMAND=$TEST_NPM_PARENT
if npm_install_global @openai/codex@latest; then exit 1; fi
sleep 1.1
test ! -e "$TEST_ORPHAN_MARKER"
printf 'npm cancellation terminates the complete attempt before fallback: passed\n'
