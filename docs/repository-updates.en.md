# Managed repository updates

[中文](repository-updates.md)

The reference project's `shells/zsh/config.zsh` checks `.zcomet/update` on Zsh startup and runs zcomet updates after seven days. This is shell logic, independent of WezTerm. We use the same interval trigger in Bash/Zsh, launching our existing repository updater in the background without systemd or zcomet.

## Update when opening a terminal

Enabled by default after deploying the new shell-common and Bash/Zsh configuration, with a seven-day interval. The first interactive launch establishes a baseline without networking. The next launch after seven days starts a background update without blocking the prompt. No new terminal means no update. The launched worker survives terminal closure; already loaded plugins take their new versions on a subsequent launch.

```bash
./setup.sh module deploy bash --yes
./setup.sh module deploy zsh --yes
./setup.sh repos schedule-status
./setup.sh repos schedule-on --interval weekly --yes
./setup.sh repos schedule-on --interval daily --yes
./setup.sh repos schedule-off --yes
```

Deployment refuses existing unmanaged configuration: inspect, back up and migrate it yourself. `schedule-on/off` now only configure terminal updates; they create no systemd services. Intervals are daily (one day), weekly (seven days), and monthly (30 days). Settings live in `~/.config/dotfiles/repo-auto-update.conf`; only recognized fields are parsed, never sourced. Set `DOTFILES_AUTO_UPDATE=0` in `~/.config/shell/local.sh` to prevent that shell from launching background checks.

Only installed clones marked `auto` are updated. Missing repositories are not installed and removed plugins stay removed. This does not upgrade apt/npm packages or runtimes, and never pulls or executes new dotfiles project code. A shared nonblocking lock prevents duplicate updates from concurrent terminals and yields to manual installations/updates. Success restarts the interval. Offline or dirty-repository failures wait at least one hour before another terminal launch can retry. Launches before the deadline do local checks only. Initialization caches still generate only during explicit install/update.

```bash
./setup.sh repos status
./setup.sh repos plan
./setup.sh repos update --yes
./setup.sh repos rollback --repo fzf-tab --yes
cat "${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/repos-auto-update.log"
```

The log retains the latest automatic attempt; failures go to `failures.tsv` and results to `last-run.tsv`. `schedule-status` prints settings, Unix timestamps and the log path. The success/baseline field includes the first baseline; missing timestamps display 0.

If you previously enabled the old timer, disable it once with `systemctl --user disable --now dotfiles-repos.timer`. The new mechanism does not manage legacy services. This laptop had no such timer when inspected.

## Manifest, manual updates and rollback

Four default Zsh plugins are managed: zsh-completions, zsh-autosuggestions, fast-syntax-highlighting and fzf-tab, declared in `modules/zsh-plugins/repositories.list`. Initial installation uses pinned commits; upstream updates record local overrides reused by later install/update/reinstallation.

Module `git-repositories.list` files and `config/repositories.list` accept seven pipe-delimited fields, blank lines and leading comments:

```text
# name|public HTTPS URL|relative data path|revision|full commit|policy|schedule
extra-suggestions|https://github.com/zsh-users/zsh-autosuggestions.git|repositories/extra-suggestions|v0.7.1|e52ee8ca55bcc56a17c828767a3f98f22a68d4eb|pinned|manual
```

- `pinned` uses the locked commit; `head` tracks the default upstream HEAD; `branch:main` tracks that branch. All entries require a full initial commit lock.
- `manual` excludes automatic updates; `auto` participates. All four default plugins use head/auto.
- `sync --yes` installs missing clones at their locked or overridden commits without deploying configuration. Explicitly sync extra entries first.
- `plan` uses networking to preview commits without writing files. `--dry-run` neither networks nor writes. `--repo NAME` selects one repository.
- Destinations stay beneath dotfiles data; duplicate names, overlapping/escaping paths, symlink destinations and credential-bearing URLs are rejected.
- Updates use mirror fallback and retain one offline rollback point in `refs/dotfiles/previous`. `rollback --repo NAME --yes` needs no networking. Dirty clones stop updates, rollback and deletion, with no reset/force. Multiple repositories do not update transactionally: earlier successes remain if a later entry fails.

Overrides live in `~/.local/state/dotfiles/repo-overrides.tsv`. To restore defaults, disable automatic updates, review/back up overrides, remove the relevant record and run `module update zsh-plugins`. Update the dotfiles project itself with an explicit `git pull --ff-only` and `setup.sh update PROFILE`.

## Verification

`tests/repo-auto-update.sh` exercises baseline, intervals, concurrent locks, offline/dirty retry, manual selection and disabling with local Git repositories. `tests/terminal-hook-docker.sh` starts actual Bash/Zsh processes in the approved Docker image, using local Git transport to test background triggering, repeat launches and disabling. These tests do not prove live upstream networking. Startup performance/no-network checks explicitly set `DOTFILES_AUTO_UPDATE=0`, separately from permitted background updates.

2026-12-02: 40 tests, Docker ShellCheck, and actual Bash/Zsh background triggering with local Git transport passed. PTY startup measurements and strace no-network checks passed with automatic updates disabled. Full workstation installation and live upstream network acceptance were not rerun.
