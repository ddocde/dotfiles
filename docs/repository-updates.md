# 插件仓库更新

[English](repository-updates.en.md)

参考源项目 `shells/zsh/config.zsh`：Zsh 启动时检查 `.zcomet/update` 时间，超过 7 天执行 zcomet 更新。这是 Shell 逻辑，与 WezTerm 无关。本项目采用相同的时间间隔触发方式，由 Bash/Zsh 启动后台进程执行现有 `repos update`，不依赖 systemd，也不引入 zcomet。

## 打开终端自动更新

部署新版 shell-common 与 Bash/Zsh 配置后默认开启，间隔 7 天。首次打开交互 Shell 只记录计时起点，不联网；满 7 天后的下一次打开终端触发后台更新，不阻塞提示符。没有打开新终端就不会触发；已经打开的窗口无需保持在线，当前窗口的已加载插件在下次打开时使用新版本。

```bash
./setup.sh module deploy bash --yes
./setup.sh module deploy zsh --yes
./setup.sh repos schedule-status
./setup.sh repos schedule-on --interval weekly --yes
./setup.sh repos schedule-on --interval daily --yes
./setup.sh repos schedule-off --yes
```

部署仍会拒绝已有非本项目配置；先检查、备份和自行迁移，不强制覆盖。`schedule-on/off` 现在只修改本地终端更新设置；不创建或调用 systemd 服务。支持 daily（1 天）、weekly（7 天）、monthly（30 天）。设置保存在 `~/.config/dotfiles/repo-auto-update.conf`，只解析白名单字段，不 source 文件内容。也可以在 `~/.config/shell/local.sh` 设置 `DOTFILES_AUTO_UPDATE=0`，让当前 Shell 不启动后台检查。

后台只更新已安装且清单中标记 `auto` 的 Git 克隆；不安装缺失仓库，不恢复已卸载插件，不更新 apt/npm/运行时，也不自动拉取或执行 dotfiles 项目的新代码。共享的非阻塞运行锁避免多窗口重复更新，并避让手动安装/更新。成功后重新计时；断网或脏仓库失败后，至少 1 小时才允许下次终端启动重试。未到期启动仅作本地检查。初始化缓存仍只在显式 install/update 时生成。

```bash
./setup.sh repos status
./setup.sh repos plan
./setup.sh repos update --yes
./setup.sh repos rollback --repo fzf-tab --yes
cat "${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/repos-auto-update.log"
```

日志保存最近一次自动尝试，失败摘要在 `failures.tsv`，执行结果在 `last-run.tsv`。`schedule-status` 显示开关、间隔、Unix 时间戳与日志路径。首次计时起点也显示在 success/baseline 字段；缺失显示 0。

旧版本若手动开启过 systemd timer，需要一次性执行 `systemctl --user disable --now dotfiles-repos.timer` 关闭旧任务；新机制不会管理旧服务。本机核查时该 timer 不存在。

## 托管清单、手动更新与回滚

默认管理四个 Zsh 插件：zsh-completions、zsh-autosuggestions、fast-syntax-highlighting、fzf-tab，清单在 `modules/zsh-plugins/repositories.list`。首次安装锁定提交；跟随上游后将新提交记录为本机覆盖，后续 install/update/重装复用它。

也读取模块的 `git-repositories.list` 与 `config/repositories.list`。每行七列，支持空行和行首注释：

```text
# 名称|公开 HTTPS URL|data 下相对目录|revision|完整 commit|policy|schedule
extra-suggestions|https://github.com/zsh-users/zsh-autosuggestions.git|repositories/extra-suggestions|v0.7.1|e52ee8ca55bcc56a17c828767a3f98f22a68d4eb|pinned|manual
```

- `pinned` 更新到锁定提交；`head` 跟随远端默认 HEAD；`branch:main` 跟随指定分支。所有条目必须提供首次同步的完整提交锁。
- `manual` 仅手动更新；`auto` 参与终端自动更新，四个默认插件均为 head/auto。
- `sync --yes` 安装缺失克隆并同步锁定提交或本机覆盖，不部署配置；额外清单先显式 sync。
- `plan` 联网查看旧/新提交，不写文件；`--dry-run` 不联网、不写文件。可用 `--repo NAME` 选择单个仓库。
- 目标限制在 dotfiles 数据目录，拒绝重复名称、重叠/越界路径、符号链接目标和含凭据 URL。
- 更新遵循镜像回退，保留 `refs/dotfiles/previous` 一个离线回滚点；`rollback --repo NAME --yes` 不联网。脏仓库拒绝更新、回滚与删除，不 reset/force。多仓库更新不是事务，失败前已成功的仓库保持新提交。

覆盖记录在 `~/.local/state/dotfiles/repo-overrides.tsv`。如需恢复默认提交，先关闭自动更新、审阅/备份覆盖记录，删除对应行再执行 `module update zsh-plugins`。项目自身仍由用户执行 `git pull --ff-only` 和 `setup.sh update PROFILE`。

## 验证

`tests/repo-auto-update.sh` 使用本地 Git 仓库验证间隔、首次计时、多进程锁、断网/脏仓库重试、manual 选择和关闭；`tests/terminal-hook-docker.sh` 在指定 Docker 镜像内实际启动 Bash/Zsh，使用本地 Git transport 验证后台触发、重复启动和关闭。不会用这些测试冒充真实公网更新成功。Shell 性能/禁止联网测试显式设置 `DOTFILES_AUTO_UPDATE=0`，与允许的后台更新分开验收。

2026-12-02 验证：40 项测试、Docker ShellCheck、实际 Bash/Zsh 本地 Git 后台触发测试通过；关闭自动更新时的 PTY 启动测量和 strace 禁止联网检查通过。本轮没有重新安装完整 workstation，也没有把本地 Git transport 测试标记为真实公网更新验收。
