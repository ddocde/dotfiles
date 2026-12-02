[简体中文](decision-log.md)

# Decision log

- Shell is the orchestration language; no Rust CLI is required.
- Profiles compose modules; dependencies are a stable DAG.
- Installation and xdotter deployment are separate stages.
- China networking is the default, centralized policy.
- Codex and Claude are the documented npm `latest` exceptions.
- Neovim, Qwen Code, Zellij, Atuin, direnv, KDE, and large shell frameworks are out of scope.
- Claude's npm distribution deprecation is accepted technical debt.

- Per the updated user preference, Bash/Zsh terminal launches trigger due Git updates in the background every seven days by default, without systemd. Foreground startup does not wait; opt-out and retry cooldown are supported.
