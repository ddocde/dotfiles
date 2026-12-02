# AI skills and private migration

[中文](ai-skills.md)

The developer and workstation profiles include `ai-skills`: `dotfiles-maintainer`, `rust-dev`, and `engineering-task-delivery`. `.agents/skills` is the single source of truth. Rust includes a dependency lookup script and workspace templates. Engineering delivery contains the general workflow without private project case studies. Maintenance and delivery have English instructions; Rust is written in English.

```bash
./setup.sh module plan ai-skills
./setup.sh module deploy ai-skills --dry-run --yes
./setup.sh module deploy ai-skills --yes
./setup.sh module doctor ai-skills --yes
```

xdotter reads `.agents/xdotter.toml`: Codex receives directory links and Claude receives links to individual resource files, all pointing to the same sources. This avoids parent traversal and source symlinks prohibited by xdotter 0.5.2. Add new resources to the manifest. Keep the checkout in place and redeploy after updates. Uninstall removes managed links. Existing skills are never overwritten; inspect and relocate them yourself before deployment.

## Private skills from the current laptop

Device debugging skills, internal addresses and personal case studies stay outside public GitHub. Export reads non-hidden skills in `${CODEX_HOME:-~/.codex}/skills` and retains their text resource trees. Original public-skill snapshots are reference-only; only extra private skills are deployed. System skills, plugins, login state, Git identity, SSH/GPG, shell local files and account configuration are excluded.

```bash
# Old computer: destination must not exist and must be outside every Git worktree
./setup.sh migration export "$HOME/dotfiles-private-skills" --dry-run --yes
./setup.sh migration export "$HOME/dotfiles-private-skills" --yes
```

Directories use mode 700 and files use 600 (700 for executable files), with a SHA256 inventory. Suspected password, token and private-key lines become REDACTED. Counts appear in `manifest.json` under `redacted_lines`. Filtering is heuristic: review locally before transfer and safely repair affected instructions or scripts. Originals stay unchanged. Binary resources and unsupported symlinks cause errors. The bundle still contains private work context: never publish it. Transfer the entire directory through your own secure channel, preserving permissions.

```bash
# New computer: install the public environment and place the bundle permanently first
./setup.sh migration plan "$HOME/dotfiles-private-skills"
./setup.sh migration import "$HOME/dotfiles-private-skills" --dry-run --yes
./setup.sh migration import "$HOME/dotfiles-private-skills" --yes
```

Import checks the file inventory, checksums, ownership, permissions and all target conflicts before deployment. xdotter links extra skills into Codex and Claude; repeated imports are idempotent. Keep the bundle at the same path: import links to it without copying. Checksums detect damage, not authenticity; import only trusted, reviewed bundles. Currently limited to the supported Linux x86_64 xdotter platform. Private cases from original public skills are not automatically merged; their full snapshots remain under `skills/` in the bundle.

## Isolated verification

```bash
./scripts/docker-build-test.sh
docker run --rm --network none --env DOTFILES_DOCKER_TEST=1 \
  --mount "type=bind,src=$PWD,dst=/opt/dotfiles,readonly" \
  dotfiles-test:local bash tests/skills-docker.sh
```

Tests cover public deployment, repeat, doctor, uninstall, existing-directory protection, private export/import, credential filtering, dry-run and tamper rejection. Nothing is deployed onto the host.

2026-12-02: these isolated tests, two imports of the actual four-skill bundle, and public doctor passed. The existing 39 tests, Docker build ShellCheck, link checks for 56 documents, and validation of all three skills passed. The full workstation network installation was not rerun for this change.
