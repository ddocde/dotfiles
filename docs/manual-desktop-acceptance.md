# 图形界面与新机人工验收

[English](manual-desktop-acceptance.en.md)

本清单用于你本人在有图形界面的 Ubuntu 24.04 x86_64 电脑上验收。Docker 的 CLI、Lua 解析和隔离 dconf 结果不代表真实显示效果。当前笔记本的旧配置没有被自动替换；已有配置冲突必须先检查、备份并自行迁移。账号、密钥、代理地址与硬件驱动另行配置。

## 1. 记录基线

记录仓库 `git rev-parse HEAD`、Ubuntu 版本、X11/Wayland、屏幕缩放与 GPU/驱动版本。先保存旧配置及当前偏好的截图；不要在公开报告中附带用户名、公司地址、账号或 Token。完整新机安装按[安装文档](installation.md)，容器测试按[Docker 指南](manual-verification.md)。

## 2. WezTerm

可先指定仓库配置启动独立窗口，不必切换默认配置：

```bash
wezterm --config-file "$PWD/modules/wezterm/config/wezterm.lua" show-keys
wezterm --config-file "$PWD/modules/wezterm/config/wezterm.lua" start
```

- [ ] 无 Lua 错误，启动 Zsh；字体大小 16.5、配色 Gruvbox Material、中文与 Nerd Font 图标显示正常。
- [ ] 背景透明度 0.8 在当前合成器下符合预期；记录系统不支持或显示不同的情况。
- [ ] Ctrl+Shift+P 打开命令面板，Ctrl+Shift+R 重载配置，Super+F 切换全屏。
- [ ] 验证三等分和四等分动作、Alt+h/j/k/l 切换分屏；如命令面板中找不到动作，记录现象，不把 Lua 解析通过当作可用。
- [ ] 标签栏在底部、单标签隐藏、滚动条和窗口关闭行为符合个人习惯。

`max_fps=165` 是配置上限，不是已测得的实际帧率。

## 3. Shell、Git 与 AI skills

- [ ] 新开 Bash/Zsh：提示符、历史搜索、补全、建议和语法高亮可用；不等待后台更新完成。
- [ ] 在临时子 Shell 检查 `type proxy_on proxy_off ll gs`；测试代理开关后退出子 Shell，避免影响原会话代理。
- [ ] `./setup.sh doctor workstation --yes` 通过；缺失项按对应模块修复，不强制覆盖旧配置。
- [ ] `./setup.sh repos schedule-status` 显示默认开启及 weekly；首次只计时。不要为人工验收修改时间戳或等待一周，确定性触发测试见 `tests/terminal-hook-docker.sh`。
- [ ] Git 公共设置生效，姓名邮箱在本机 `~/.config/git/config.local` 配置；没有把身份或认证资料提交到仓库。
- [ ] Codex 与 Claude 能发现三个公共技能；按[私有迁移说明](ai-skills.md)转移私有包，审查 REDACTED 行，在新机验证两个私有调试技能。登录凭据另行设置。

## 4. GNOME 偏好（可选）

```bash
./setup.sh desktop plan
```

先检查白名单和已有备份。决定采用这些设置后，才执行 `./setup.sh desktop apply --yes`，检查触控板点击、窗口按钮、时钟等；需要恢复时执行 `./setup.sh desktop restore --yes`。restore 使用状态目录中首次保存的原值，已有历史备份时不一定等于本轮开始的值。不要把整份 dconf、显示器布局或硬件参数纳入公共配置。

## 5. 验收记录

为每项记录“通过 / 失败 / 不适用”，附代码提交、日期、环境、实际现象和必要的脱敏截图。保留失败证据后修复并复测。只有这些检查实际完成后，才能把台账中的 GUI、新机迁移状态改成通过。
