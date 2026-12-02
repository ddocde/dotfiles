#!/usr/bin/env bash
set -Eeuo pipefail
[[ ${DOTFILES_DOCKER_TEST:-0} == 1 && -f /.dockerenv ]] || { echo 'Docker test only' >&2; exit 1; }
ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
HOME=$(mktemp -d)
export HOME XDG_CONFIG_HOME="$HOME/.config" XDG_DATA_HOME="$HOME/.local/share"
export XDG_STATE_HOME="$HOME/.local/state" XDG_CACHE_HOME="$HOME/.cache"
cd "$ROOT"
./setup.sh module deploy ai-skills --dry-run --yes
[[ ! -e $HOME/.codex ]]
./setup.sh module deploy ai-skills --yes
./setup.sh module deploy ai-skills --yes
./setup.sh module doctor ai-skills --yes
./setup.sh module uninstall ai-skills --yes
[[ ! -e $HOME/.codex/skills/rust-dev ]]
mkdir -p "$HOME/.codex/skills/rust-dev"
echo keep >"$HOME/.codex/skills/rust-dev/personal"
if ./setup.sh module deploy ai-skills --yes; then exit 1; fi
[[ $(cat "$HOME/.codex/skills/rust-dev/personal") == keep ]]
rm -r "$HOME/.codex/skills/rust-dev"
mkdir -p "$HOME/.codex/skills/private-fixture/references"
printf '%s\n' '---' 'name: private-fixture' 'description: fixture' '---' >"$HOME/.codex/skills/private-fixture/SKILL.md"
printf '%s\n' 'Keep this evidence.' 'password=fixture-secret' >"$HOME/.codex/skills/private-fixture/references/evidence.md"
bundle="$HOME/private-bundle"
./setup.sh migration export "$bundle" --dry-run --yes
[[ ! -e $bundle ]]
./setup.sh migration export "$bundle" --yes
python3 - "$bundle" <<'PY'
from pathlib import Path
import sys
assert all(b'fixture-secret' not in p.read_bytes() for p in Path(sys.argv[1]).rglob('*') if p.is_file())
PY
rm -r "$HOME/.codex/skills/private-fixture"
mkdir -p "$HOME/.claude/skills/private-fixture"
echo keep >"$HOME/.claude/skills/private-fixture/personal"
if ./setup.sh migration import "$bundle" --yes; then exit 1; fi
[[ ! -e $HOME/.codex/skills/private-fixture ]]
[[ $(cat "$HOME/.claude/skills/private-fixture/personal") == keep ]]
rm -r "$HOME/.claude/skills/private-fixture"
./setup.sh migration plan "$bundle"
[[ ! -e $HOME/.codex/skills/private-fixture ]]
./setup.sh migration import "$bundle" --dry-run --yes
[[ ! -e $HOME/.codex/skills/private-fixture ]]
./setup.sh migration import "$bundle" --yes
./setup.sh migration import "$bundle" --yes
[[ -L $HOME/.codex/skills/private-fixture && -L $HOME/.claude/skills/private-fixture/SKILL.md ]]
printf 'tampered\n' >>"$bundle/skills/private-fixture/SKILL.md"
if ./setup.sh migration import "$bundle" --yes; then exit 1; fi
echo 'skills: deploy/repeat/doctor/uninstall/conflict/dry-run/private roundtrip/tamper passed'
