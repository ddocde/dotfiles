# Acceptance ledger

[中文](completion-ledger.md)

Scope: Ubuntu 24.04 x86_64 with standard HOME/XDG paths. Current regression, historical evidence and pending manual checks are separate; Docker does not prove a complete laptop migration.

## Current regression: 2026-12-02

Frozen code under test: `890823fc7729026c897bd82c207816fb53ae94e4`. Actual installation exposed an npm cancellation/retry race in `f04de43`. Implementation changed only after that run exited; the new early-launcher-exit regression fails on the old version and passes on the fix. Only documentation changes during the current run. Read-only checkout, `dotfiles-test:local` derived from the prescribed Ubuntu image, container `dotfiles-regression-20261202`.

| Item | Status | Evidence and limits |
| --- | --- | --- |
| Static build, ShellCheck, unit/integration suite | Passed | 40 tests, including terminal update intervals, concurrency, offline/dirty recovery and opt-out |
| Workstation install→repeat→doctor→uninstall→reinstall→doctor | Passed | 08:19:53Z–08:28:16Z; all six phases, exit 0 and ACCEPTANCE PASSED |
| Bootstrap starting from empty user directories | Resumed after failures | Initially no .local/share, .cargo or Rust toolchains; restored the initial directory after network failure, not an uninterrupted fresh-bootstrap pass |
| Public AI skills and private migration protection | Passed | tests/skills-docker.sh: repeat deployment, doctor, uninstall, conflicts, dry-run, filtering and tamper rejection |
| Bash/Zsh terminal-triggered background updates | Passed | tests/terminal-hook-docker.sh: real shells, local Git transport, prompt returns while Git is blocked, repeat and disable; not live upstream network acceptance |
| GNOME whitelist apply/repeat/restore | Isolated backend passed | tests/desktop-docker.sh: real D-Bus/dconf without a graphical session |
| C/C++/Rust/Go/Node/Python behavior | Passed after reinstallation | tests/toolchains-docker.sh: compile/run and Python venv/SSL/SQLite |
| Private npmrc preservation | Passed | Removed nrm first, reinstalled with scope/token fixture present, preserved bytes, restored and passed full doctor |
| PTY measurement and no-network startup checks | Passed | tests/shell-startup-docker.sh with DOTFILES_AUTO_UPDATE=0; command guards and strace passed |
| npm cancellation/retry race | Fixed and passed | Final regression case exits 1 on the old library and 0 on the fix; 40 tests and actual lifecycle pass |
| Credentials boundary and default updates | Passed | No user .npmrc, Codex auth.json or Claude credentials; default enabled=1, weekly |
| Bilingual docs and three public skills | Passed | 58 document link/pair checks and three skill validators |

The first direct-network attempt installed system apt packages from the image baseline and bootstrapped Rust/Go from empty user directories. Python then failed with exit 124: the mirror returned 403 and the official source transferred about 30–40 KB/s, exhausting its 900-second budget. This is not a pass. Separate empty-directory trials with full/selective proxies were deliberately interrupted because Rust's fallback link was slow; their logs remain available. The final run restores the first directory, inherits existing proxies and uses NO_PROXY for domestic mirrors, Rust's official host and npm's official registry, then continues the complete lifecycle.

Before the fix, delayed npm cleanup after the mirror timeout overlapped the official Claude install, causing TAR_ENTRY_ERROR and spawn sh ENOENT (254). The wrapper now stays alive after TERM until GNU timeout completes its process-group KILL before retry. Real failure logs and before/after regression evidence are retained.

This is an empty-directory start resumed after a network failure. It reuses Rust/Go and system apt packages installed during the first attempt; no installed user tools are copied from another environment. Archive/npm download caches may be reused. It is neither an uninterrupted fresh bootstrap nor a cache-free speed benchmark, and does not prove installation works without proxies on every network. Raw logs may contain image-specific addresses and remain outside public Git.

The container is retained for inspection:

```bash
docker ps --filter name=dotfiles-regression-20261202
docker exec dotfiles-regression-20261202 tail -n 30 /tmp/dotfiles-regression-lifecycle.log
```

To enter the installed environment, override the image's default HOME/XDG:

```bash
docker exec -it \
  --env HOME=/home/tester/dotfiles-acceptance \
  --env XDG_CONFIG_HOME=/home/tester/dotfiles-acceptance/.config \
  --env XDG_DATA_HOME=/home/tester/dotfiles-acceptance/.local/share \
  --env XDG_STATE_HOME=/home/tester/dotfiles-acceptance/.local/state \
  --env XDG_CACHE_HOME=/home/tester/dotfiles-acceptance/.cache \
  dotfiles-regression-20261202 zsh -l
```

For networking, pass existing proxies and NO_PROXY as described in [network configuration](network-and-mirrors.en.md). Docker does not inherit them automatically.

Current PTY readiness milliseconds: Bash first 78.14, subsequent five-sample median 69.24; Zsh first 635.41, median 633.39. Background updates were disabled and configuration caches warmed. This is neither a physical cold boot nor GUI rendering, and cross-container historical numbers do not prove improvement.

Persistent private evidence is stored at host `~/.local/state/dotfiles/acceptance/20261202`, with directories 700 and files 600: metadata.json, artifacts.sha256, actual installation/failure logs, version/ownership state, startup samples and strace. Historical failures.tsv is retained and does not mean final doctor failed. No proxy endpoints or real credentials are recorded; raw logs are not uploaded to GitHub.

Host logs: `/tmp/dotfiles-regression-fixed-static-20261202.log`, `/tmp/dotfiles-regression-lifecycle-20261202.log`, `/tmp/dotfiles-regression-skills-20261202.log`, `/tmp/dotfiles-regression-terminal-20261202.log`, `/tmp/dotfiles-regression-desktop-20261202.log`. Current code checksums: `/tmp/dotfiles-regression-fixed-code-20261202.sha256`; original code checksums: `/tmp/dotfiles-regression-code-20261202.sha256`; first-attempt raw log: `/tmp/dotfiles-regression-direct-failed-20261202.log`. These /tmp files are working copies; persistent copies are in the private evidence directory above.

## Pending manual acceptance

Follow [desktop and new-machine acceptance](manual-desktop-acceptance.en.md): WezTerm fonts, glyphs, opacity and shortcuts; visible GNOME effects; switching the current laptop's old configuration; actual new-machine installation, private bundle transfer and skill discovery in AI clients. Host configuration remains untouched and the private bundle is not uploaded to GitHub; these items cannot be marked complete.

Full toolsets on Ubuntu 20/22/26 lack target-version acceptance. ARM, macOS and Termux full installation remain unsupported. Displays, fingerprints, power settings, drivers, accounts and keys are outside public configuration cloning. The systemd timer was replaced by terminal-triggered Bash/Zsh updates and is no longer pending implementation.

## Historical acceptance

On 2026-11-20, code `4248034` passed 39 tests, the minimal lifecycle, two workstation lifecycle runs and a separate empty-user-tool-directory bootstrap. Historical containers include dotfiles-closeout-minimal, dotfiles-final-lifecycle and dotfiles-fresh-v5; reused runtimes and fresh installation were distinguished. apt TUNA recovery, single-module runtime ownership, private npmrc, toolchain examples and YAML LSP initialize/shutdown passed then, without implying they were rerun now.

Historical same-container PTY milliseconds: Bash first 158.66, subsequent five-sample median 127.95; Zsh first 799.69, median 674.27. Not physical cold boot or GUI rendering. An early 6451.10 ms Zsh sample remains in raw evidence and must not be mixed with warm samples. Cross-container figures do not prove a performance improvement.

Historical fixes addressed font transfer budgets, npm returning zero despite native dependency failure, cancellation/orphan processes and ENOTEMPTY, nrm's dedicated-config behavior, versioned rustup-init locks and locked Python precompiled bootstrap. One run failed after setup.sh was edited during execution; it was excluded and frozen code was retested. This regression also freezes implementation.

Historical host logs include `/tmp/dotfiles-frozen-lifecycle.log`, `/tmp/dotfiles-fresh-home-v5.log`, `/tmp/dotfiles-owned-runtime.log`, `/tmp/dotfiles-npm-config-final.log` and `/tmp/dotfiles-shell-startup-final-v2.log`. Latest public CI: [Actions](https://github.com/ddocde/dotfiles/actions/workflows/check.yml).
