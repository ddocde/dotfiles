# 收尾验收台账

[English](completion-ledger.en.md)

范围：Ubuntu 24.04 x86_64，标准 HOME/XDG 路径。以下区分当前回归、历史证据与尚待人工确认的项目，不把 Docker 结果当作整台电脑迁移完成。

## 当前回归：2026-12-02

当前冻结测试版本为 `890823fc7729026c897bd82c207816fb53ae94e4`。旧版 `f04de43` 在实际安装中暴露 npm 取消/重试竞态；旧流程退出后才修改实现，新增的父进程提前退出用例在旧版失败、修复版通过。当前版本运行期间仅整理文档。源码只读挂载，使用指定 Ubuntu 镜像构建的 `dotfiles-test:local`，容器为 `dotfiles-regression-20261202`。

| 项目 | 状态 | 证据与范围 |
| --- | --- | --- |
| 静态构建、ShellCheck、单元与集成测试 | 通过 | 40 项测试；含终端自动更新间隔、并发、断网/脏仓库恢复与关闭 |
| workstation 安装→重复→doctor→卸载→重装→doctor | 通过 | 08:19:53Z–08:28:16Z；六阶段顺序完整，退出码 0、ACCEPTANCE PASSED |
| 从空用户目录开始的引导 | 有失败后续装 | 最初没有 .local/share、.cargo 或 Rust toolchains；网络失败后恢复首轮目录继续，不计为单次无中断全新引导 |
| 公共 AI skills 与私有迁移保护 | 通过 | tests/skills-docker.sh；重复部署、doctor、卸载、冲突、dry-run、过滤和篡改拒绝 |
| Bash/Zsh 终端触发后台更新 | 通过 | tests/terminal-hook-docker.sh；真实 Shell、本地 Git transport、阻塞 Git 时前台仍返回、重复启动及关闭；不等于真实公网更新验收 |
| GNOME 白名单应用/重复/恢复 | 隔离后端通过 | tests/desktop-docker.sh；真实 D-Bus/dconf，没有图形会话 |
| C/C++/Rust/Go/Node/Python 功能 | 重装后通过 | tests/toolchains-docker.sh 实际编译执行与 Python venv/SSL/SQLite |
| 用户 npmrc 保护 | 通过 | 先卸载 nrm，再在 scope/token 样本存在时实际重装；样本字节不变，随后恢复并通过完整 doctor |
| Shell PTY 测量与禁止联网检查 | 通过 | tests/shell-startup-docker.sh；DOTFILES_AUTO_UPDATE=0，命令拦截及 strace 检查通过 |
| npm 取消/重试竞态 | 修复并通过 | 旧版最终回归用例退出 1，修复版退出 0；40 项测试与真实完整生命周期通过 |
| 凭据边界与默认自动更新 | 通过 | 没有 .npmrc、Codex auth.json 或 Claude credentials；默认 enabled=1、weekly |
| 中英文文档与三个公共 skills | 通过 | 58 份文档配对/链接检查；三个 skill validator 通过 |

首轮直连从镜像基础状态安装了系统 apt 包，并从空用户目录引导 Rust、Go；随后 Python 镜像返回 403，官方源约 30–40 KB/s，在 900 秒预算耗尽后以 124 失败。这次不计为通过。另在新空目录尝试全量代理及分流代理，因 Rust 回退链路较慢主动中止，日志同样保留。最终恢复首轮目录，继承现有代理并用 NO_PROXY 让国内镜像、Rust 官方源及 npm 官方仓库走直连，继续验证完整生命周期。

修复前，Claude 镜像超时后旧 npm 清理与官方安装重叠，出现 TAR_ENTRY_ERROR 和 spawn sh ENOENT（254）。包装器现在在 TERM 后保持存活，直到 GNU timeout 的进程组 KILL 完成，再允许官方重试；修复前后的复现用例和真实失败日志均保留。

最终运行属于“空目录起步、网络失败后续装”，复用首轮已安装的 Rust/Go 与系统 apt 包；没有从其他环境复制已安装用户工具。归档/npm 下载缓存可复用。这不是一次不中断的全新引导，也不是无缓存速度基准；不能证明所有网络下无代理安装均可成功。原始日志可能包含基础镜像环境地址，不提交公开仓库。

容器保留供本人检查：

```bash
docker ps --filter name=dotfiles-regression-20261202
docker exec dotfiles-regression-20261202 tail -n 30 /tmp/dotfiles-regression-lifecycle.log
```

进入已安装环境时，覆盖镜像默认的 HOME/XDG：

```bash
docker exec -it \
  --env HOME=/home/tester/dotfiles-acceptance \
  --env XDG_CONFIG_HOME=/home/tester/dotfiles-acceptance/.config \
  --env XDG_DATA_HOME=/home/tester/dotfiles-acceptance/.local/share \
  --env XDG_STATE_HOME=/home/tester/dotfiles-acceptance/.local/state \
  --env XDG_CACHE_HOME=/home/tester/dotfiles-acceptance/.cache \
  dotfiles-regression-20261202 zsh -l
```

需要联网时按[网络说明](network-and-mirrors.md)另行传入现有代理与 NO_PROXY。容器不会从宿主机自动取得这些变量。

本轮 PTY 交互就绪时间（毫秒）：Bash 首测 78.14、后五轮中位数 69.24；Zsh 首测 635.41、中位数 633.39。自动更新已关闭、配置缓存已预热；不是物理冷启动或 GUI 绘制，也不据跨容器历史数值宣称性能提升。

完整私有证据保存在主机 `~/.local/state/dotfiles/acceptance/20261202`，目录 700、文件 600，包含 metadata.json、artifacts.sha256、真实安装/失败日志、版本/所有权记录、启动样本和 strace。历史 failures.tsv 保留，不代表最终 doctor 失败。没有保存代理端点或真实账号凭据，也没有把原始日志上传 GitHub。

主机日志：`/tmp/dotfiles-regression-fixed-static-20261202.log`、`/tmp/dotfiles-regression-lifecycle-20261202.log`、`/tmp/dotfiles-regression-skills-20261202.log`、`/tmp/dotfiles-regression-terminal-20261202.log`、`/tmp/dotfiles-regression-desktop-20261202.log`。当前代码校验清单为 `/tmp/dotfiles-regression-fixed-code-20261202.sha256`；旧版清单为 `/tmp/dotfiles-regression-code-20261202.sha256`；首轮失败原始日志为 `/tmp/dotfiles-regression-direct-failed-20261202.log`。这些 /tmp 文件是工作副本，持久副本位于上述私有证据目录。

## 仍待人工确认

按[图形界面与新机人工验收](manual-desktop-acceptance.md)逐项记录：WezTerm 字体、图标、透明度与快捷键；GNOME 实际外观；当前笔记本旧配置切换；真实新电脑安装、私有包传输及 AI 客户端技能发现。宿主机配置未切换、私有包未上传 GitHub，不能将这些项目标记为完成。

Ubuntu 20/22/26 完整工具集尚无对应实装验收；ARM、macOS、Termux 的完整安装尚不支持。屏幕、指纹、电源、驱动、账号和密钥不属于公共配置克隆范围。systemd 定时器已被 Bash/Zsh 终端触发机制替代，不再列为待开发功能。

## 历史验收

2026-11-20，代码 `4248034` 完成 39 项测试、minimal 生命周期、连续两轮 workstation 生命周期和独立空用户工具目录引导。历史容器包括 dotfiles-closeout-minimal、dotfiles-final-lifecycle、dotfiles-fresh-v5；既有运行时复用与空目录新装分别记录。apt 清华失败恢复、单模块运行时所有权、私有 npmrc、实际工具链示例和 YAML LSP initialize/shutdown 均有当时通过记录，不冒充本轮复测。

当时同容器 PTY 数据（毫秒）：Bash 首测 158.66、后五轮中位数 127.95；Zsh 首测 799.69、中位数 674.27。不是物理冷启动或 GUI 绘制；早期 6451.10 ms 的 Zsh 样本保留在原始记录，不能与热样本混用。跨容器数据不能直接当性能改善证明。

历史修复包括字体下载预算、npm 原生依赖失败却返回零、取消后的子进程/ENOTEMPTY、nrm 独立配置路径、rustup-init 版本锁和 Python 锁定预编译引导。曾有一次运行中编辑 setup.sh 导致读取错位；该次不计通过，之后冻结代码重新执行。本轮同样保持实现冻结。

历史主机日志包括 `/tmp/dotfiles-frozen-lifecycle.log`、`/tmp/dotfiles-fresh-home-v5.log`、`/tmp/dotfiles-owned-runtime.log`、`/tmp/dotfiles-npm-config-final.log`、`/tmp/dotfiles-shell-startup-final-v2.log`。最新公开 CI 见 [Actions](https://github.com/ddocde/dotfiles/actions/workflows/check.yml)。
