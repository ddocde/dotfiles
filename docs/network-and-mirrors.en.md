[简体中文](network-and-mirrors.md)

# Network and mirrors

Priority is `--network`, `DOTFILES_NETWORK_MODE`, `~/.config/dotfiles/network.env`, then `china`. China mode uses npmmirror, RsProxy, `goproxy.cn`, Tsinghua PyPI, and verified GitHub mirror fallbacks; official mode uses npmjs, upstream Rust, `proxy.golang.org`, and PyPI. Auto mode probes GitHub with a short timeout.

Proxy environment variables are inherited without persistence. Ubuntu install/update defaults to TUNA for base archives (`--apt-mirror keep` opts out). Third-party repository modules such as VS Code are separate; those modules verify the signing-key fingerprint first.

Interactive Bash and Zsh sessions provide shared `proxy_on` and `proxy_off` helpers. `proxy_on` uses `DOTFILES_PROXY_URL` when set and otherwise defaults to `http://127.0.0.1:7897`; `DOTFILES_NO_PROXY` can replace the loopback-only bypass list. Machine- or company-specific values belong in `~/.config/shell/local.sh`, not in tracked files.

Downloads use temporary files, a 10-second connect timeout, a 180-second transfer timeout, one retry with a 180-second retry budget, and a 30-second low-speed limit of 1 KiB/s. Then the next endpoint is attempted. Curl retry budgeting may allow the last attempt to finish beyond the retry budget. GitHub Release assets and pinned Git repositories try the project-author-verified `ghfast.top` and `mirror.ghproxy.com` endpoints in China mode, then fall back to the official GitHub URL. SHA256 and commit locks are still checked after a mirror succeeds.

apt uses eight retries and 30-second HTTP/HTTPS timeouts. Ubuntu 20+ defaults to TUNA during install/update, independently of `--network`; `--apt-mirror keep` retains existing sources. For a locally approved repository mirror, set `DOTFILES_VSCODE_APT_REPO` or `DOTFILES_WEZTERM_APT_REPO` in `~/.config/dotfiles/network.env`; never put credentials in those URLs.

## Ubuntu apt mirror

```bash
./setup.sh install workstation --yes --network china --apt-mirror tuna
# Or switch sources separately, without installing tools:
./setup.sh apt-mirror tuna --yes
./setup.sh apt-mirror restore --yes
```

The implementation reads `/etc/os-release`, requires Ubuntu 20.04 or newer, and retains existing release codenames, suites, components, and signing keys. Both traditional `.list` and DEB822 `.sources` files are supported. x86 uses the TUNA Ubuntu archive; supported ports architectures use ubuntu-ports. Company/custom Ubuntu base mirrors are also replaced. Base archives are identified by official URLs, the Ubuntu archive key, or base components (restricted/universe/multiverse); third-party-only repositories are preserved. Ambiguous third-party repositories that reuse these identifiers require review with dry-run. The host apt files are system configuration, not xdotter symlinks.

Following [TUNA's guidance](https://mirrors.tuna.tsinghua.edu.cn/help/ubuntu/), the official `security.ubuntu.com` endpoint is retained. This switch does not accelerate VS Code, WezTerm, or other third-party repositories.

Before each first change, the original source file is preserved next to it with a `.dotfiles-original` suffix. Repeated switching retains that backup. Restore checks the current file against the expected transformed backup and refuses to overwrite subsequent manual edits. Backups remain available after restoration. No `trusted=yes`, signature bypass, or signing-key change is introduced. `--dry-run` does not create backups or invoke sudo. Standalone switching/restoration does not refresh apt indexes; install/update refresh indexes in the normal batch package stage, or run `sudo apt-get update` yourself after a standalone switch.

This adapts apt source formats across Ubuntu 20+; it does not upgrade Ubuntu, revive end-of-life release repositories, or guarantee that every workstation package exists on older releases.

## Runtime and npm fallback

In China mode npm/Node/Rust get a 600-second primary attempt, then a 900-second official attempt after failure (including timeout). Each timeout allows 10 seconds for termination before killing remaining children. Both failures remain non-zero. npm has one fetch retry and a 30-second request timeout. Locked versions, the independent npm prefix, rustup-init checksum, and Codex/Claude latest semantics are retained. Mirror retries apply to the same command; local errors can also trigger the official retry and will still fail if unresolved. An official retry changes only that command environment, not the persistent registry selected by nrm.

npm preflight is limited to selected npm tools. A failed probe warns and lets actual installation handle fallback. Minimal installation has no npm connectivity dependency. Auto mode uses a fixed GitHub reachability probe, not throughput measurement; dry-run skips that probe and previews China mode. Python/Go runtime downloads still rely on mise behavior, with no project-level alternate runtime URL.

The environment controls follow [npm configuration](https://docs.npmjs.com/cli/v11/using-npm/config/), [mise Node mirrors](https://mise.jdx.dev/lang/node.html), and [rustup environment variables](https://rust-lang.github.io/rustup/environment-variables.html).

Supported local overrides in `network.env` are:

```dotenv
DOTFILES_NETWORK_MODE=china
DOTFILES_PROXY_URL=http://127.0.0.1:7897
DOTFILES_GITHUB_MIRRORS="https://ghfast.top https://mirror.ghproxy.com"
DOTFILES_GOPROXY=https://goproxy.cn,direct
DOTFILES_PIP_INDEX_URL=https://pypi.tuna.tsinghua.edu.cn/simple
# Optional, only when your network provides an approved compatible apt mirror:
# DOTFILES_VSCODE_APT_REPO=https://packages.microsoft.com/repos/code
# DOTFILES_WEZTERM_APT_REPO=https://apt.fury.io/wez/
```

apt failure with TUNA now restores original source backups and retries index refresh and package installation once. Third-party source failures still fail if unresolved.

VS Code may be prefetched from its official CDN, and WezTerm from its Release asset. Both must match SHA256 from signed apt metadata before entering the apt archive cache. Packages at least 8 MiB try four parallel ranges, requiring HTTP 206, exact lengths and a whole-file checksum. Failure tries the next endpoint, then sequential downloading, then ordinary apt. Range attempts allow 900 seconds each; sequential package transfers allow 1800 seconds each, plus retries. These are not total wall-clock budgets.

Fixed Release archives without a size field allow 900 seconds per transfer instead of the 180-second bootstrap default. A size field also enables segmented downloading for archives such as the font package; they still require the repository-locked SHA256.

Go 1.25.1 uses NJU's mirror with official fallback and a bootstrap-only mise config/lock copied into the cache. The upstream SHA256 is fixed in modules/go/mise/mise.lock; verification stays enabled even if a mirror lacks adjacent checksum files. This uses mise's [go.download_mirror](https://mise.jdx.dev/configuration/settings.html#go-download-mirror), tested with pinned mise 2026.9.10. Normal Go/Python attempts use the same 600/900-second budgets as ordinary npm/Node/Rust.

Python 3.13.7 uses the pinned python-build-standalone 20250918 Linux x86_64 build, with SHA256 from its [official SHA256SUMS](https://github.com/astral-sh/python-build-standalone/releases/download/20250918/SHA256SUMS). Its bootstrap config/lock lives in the cache, with implicit pyenv cloning/source compilation disabled. China mode uses mise's [URL replacements](https://mise.jdx.dev/url-replacements.html) for the first GitHub mirror, then restores the official URL on failure. Checksums come from the repository lock, never regenerated from a mirror. PyPI/GOPROXY remain separate package/module mirrors.

Rustup-init is pinned to the 1.28.2 archive URL and SHA256, avoiding changed content at an unversioned endpoint. The Rust toolchain remains 1.89.0.

Installation no longer calls nrm use: nrm 2 writes HOME/.npmrc directly despite NPM_CONFIG_USERCONFIG. npm config --userconfig configures only the project's own npmrc, preserving the user's scopes/tokens. Manually invoking nrm use remains the user's explicit global registry choice.

AI CLI `latest` packages use a separate budget: 180 seconds for the mirror, then 1800 seconds for npmjs; official mode starts with 1800 seconds. Native packages can exceed 100 MiB. Each npm attempt immediately checks the CLI with `--version`, because npm may return zero after an optional native download fails. A broken CLI triggers official fallback rather than being recorded as successful. Both sources failing still returns failure.

Official attempts resolve the current native dependency and SHA512 integrity, prefetch it in ranges, verify it and import it into npm's cache before npm install latest. Transfers use four ranges below 100 MiB and sixteen at or above 100 MiB. Unsupported Range requests or failed prefetch fall back to npm's normal transfer. npm integrity checks and executable validation still apply. Cancellation ends the old attempt before retry; only npm AI-package rename staging directories inside the project's own prefix are cleaned, preventing ENOTEMPTY without clearing user global packages or .npmrc.

Fixed Release archives live in `~/.cache/dotfiles/downloads` and are checked before reuse. Legacy data/bin archives migrate only after matching current locks. Uninstall retains project Release/npm download caches. mise may remove runtime archives when uninstalling owned runtimes; Node/Go/Python reinstallation in this regression downloaded them again. Offline runtime reinstallation is not guaranteed.

## Observed network failures

During the 2026-12-02 regression, Python's GitHub mirror returned 403. The direct official source transferred about 30–40 KB/s and exceeded its 900-second budget; installation continued only after using existing proxies. Rust's mirror also returned 504 once. Mirror availability depends on the local network: having fallback does not guarantee a single successful attempt everywhere. See the [acceptance ledger](completion-ledger.en.md) for failures and retry conditions.

With an existing proxy, these public download domains can bypass it for the current session while other requests retain their proxy settings:

```bash
export NO_PROXY="${NO_PROXY:-},rsproxy.cn,.rsproxy.cn,static.rust-lang.org,mirrors.nju.edu.cn,npmmirror.com,.npmmirror.com,nodejs.org,.nodejs.org,registry.npmjs.org,mirrors.tuna.tsinghua.edu.cn"
export no_proxy="$NO_PROXY"
```

These are this run's routing conditions, not an automatic change to user proxy configuration. Pass existing uppercase/lowercase proxy variables and `--env NO_PROXY --env no_proxy` explicitly to Docker. Do not publish proxy addresses, authentication details or a full environment dump.

TLS/Range prefetch warnings can fall back to npm's normal transfer; judge the final exit status rather than a warning alone. Once the current run has exited, retry the failed module if necessary, for example `./setup.sh module install claude --network official --yes`. Do not launch concurrent installers or remove `run.flock` to bypass locking.
