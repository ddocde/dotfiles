# Manual desktop and new-machine acceptance

[中文](manual-desktop-acceptance.md)

Use this checklist personally on an Ubuntu 24.04 x86_64 computer with a graphical session. Docker CLI checks, Lua parsing and isolated dconf tests do not prove rendering. The current laptop's old configuration has not been replaced. Inspect, back up and migrate existing conflicts yourself. Accounts, keys, proxy addresses and hardware drivers require separate configuration.

## 1. Record the baseline

Record `git rev-parse HEAD`, Ubuntu version, X11/Wayland, display scaling and GPU/driver versions. Save old configuration and screenshots of current preferences. Public reports must exclude usernames, internal addresses, accounts and tokens. Follow [installation](installation.en.md) for a new machine and [Docker verification](manual-verification.en.md) for container tests.

## 2. WezTerm

Preview the repository configuration in a separate window without changing the default:

```bash
wezterm --config-file "$PWD/modules/wezterm/config/wezterm.lua" show-keys
wezterm --config-file "$PWD/modules/wezterm/config/wezterm.lua" start
```

- [ ] No Lua errors; launches Zsh; font size 16.5, Gruvbox Material colors, Chinese and Nerd Font glyphs render correctly.
- [ ] Background opacity 0.8 works as expected with the compositor; record unsupported or differing behavior.
- [ ] Ctrl+Shift+P opens the command palette, Ctrl+Shift+R reloads, Super+F toggles fullscreen.
- [ ] Exercise three-way/four-way split actions and Alt+h/j/k/l pane navigation. Record missing palette actions; passing Lua parsing alone is insufficient.
- [ ] Bottom tabs, hidden single tab, scrollbar and window-closing behavior match expectations.

`max_fps=165` is a configured cap, not a measured frame rate.

## 3. Shell, Git and AI skills

- [ ] New Bash/Zsh sessions have working prompts, history search, completion, suggestions and highlighting; they do not wait for background updates.
- [ ] In a temporary child shell, check `type proxy_on proxy_off ll gs`. Exit after testing proxy helpers so the parent session's proxy environment remains intact.
- [ ] `./setup.sh doctor workstation --yes` passes. Repair the owning module without forcing existing configuration replacements.
- [ ] `./setup.sh repos schedule-status` shows enabled/weekly by default. First launch only establishes a baseline. Do not edit timestamps or wait a week for acceptance; deterministic triggering is covered by `tests/terminal-hook-docker.sh`.
- [ ] Public Git settings work; identity stays in local `~/.config/git/config.local`, with no identity or authentication data committed.
- [ ] Codex and Claude discover all three public skills. Follow [private migration](ai-skills.en.md), review REDACTED lines, and validate the two private debugging skills on the new machine. Configure credentials separately.

## 4. GNOME preferences (optional)

```bash
./setup.sh desktop plan
```

Inspect the whitelist and existing backups first. Only if adopting these preferences, run `./setup.sh desktop apply --yes` and check touchpad tapping, window buttons and clock behavior. Use `./setup.sh desktop restore --yes` if needed. Restore uses the first saved values in state; an older backup may differ from this session's starting values. Do not publish a full dconf export, display layouts or hardware-specific parameters.

## 5. Acceptance record

Mark each item passed, failed or not applicable, with code revision, date, environment, observed behavior and necessary sanitized screenshots. Preserve failures and repeat checks after fixes. Update GUI/new-machine ledger entries only after these checks actually complete.
