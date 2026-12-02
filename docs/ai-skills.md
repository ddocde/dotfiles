# AI skills 与私有迁移

[English](ai-skills.en.md)

developer 和 workstation 默认包含 `ai-skills`。公开技能为 `dotfiles-maintainer`、`rust-dev`、`engineering-task-delivery`，源文件统一保存在 `.agents/skills`。Rust 技能包含依赖查询脚本与 workspace 模板；工程交付技能保留通用流程，排除个人项目案例。维护与工程交付技能提供英文说明，Rust 技能使用英文。

```bash
./setup.sh module plan ai-skills
./setup.sh module deploy ai-skills --dry-run --yes
./setup.sh module deploy ai-skills --yes
./setup.sh module doctor ai-skills --yes
```

xdotter 从 `.agents/xdotter.toml` 部署：Codex 使用技能目录链接，Claude 使用目录内的文件链接；两者指向同一份源码，不复制技能。此布局避免 xdotter 0.5.2 禁止的父目录跳转和源符号链接。新增资源文件时也需更新清单。仓库路径必须保留，更新后执行 deploy。卸载仅撤销清单内的链接。已有同名技能拒绝覆盖；先自行检查并迁走旧目录，再部署。

## 当前笔记本的私有技能

设备调试技能、内部地址和个人案例不上传公开 GitHub。下面的导出只读取 `${CODEX_HOME:-~/.codex}/skills` 中非隐藏技能，保留完整目录树的文本快照；公开技能的原始版本仅作参考，额外私有技能才进入导入清单。系统技能、插件、登录状态、Git 身份、SSH/GPG、Shell local 文件与账号配置不包含在内。

```bash
# 在旧电脑执行；目录必须尚不存在，且在所有 Git 工作区之外
./setup.sh migration export "$HOME/dotfiles-private-skills" --dry-run --yes
./setup.sh migration export "$HOME/dotfiles-private-skills" --yes
```

迁移包目录权限 700、文件 600（可执行文件 700），带 SHA256 清单。疑似密码、Token、私钥内容按行替换为 REDACTED，计数在 `manifest.json` 的 `redacted_lines` 中；过滤是启发式，传输前仍需本地审查。被过滤的说明或脚本需自行安全修复；原始文件保持不变。二进制和不受支持的符号链接会报错。包仍包含私有工作上下文，不能提交公开仓库；通过自己的安全渠道传输整个目录并保留权限。

```bash
# 新电脑完成公开环境安装，迁移包放到长期保留的位置后执行
./setup.sh migration plan "$HOME/dotfiles-private-skills"
./setup.sh migration import "$HOME/dotfiles-private-skills" --dry-run --yes
./setup.sh migration import "$HOME/dotfiles-private-skills" --yes
```

导入前验证文件集合、校验和、所有权、权限和全部目标冲突。xdotter 将额外技能链接到 Codex 与 Claude；重复执行幂等。导入不复制包，必须保留包路径。校验和用于发现损坏，不是签名；只导入自己信任且审查过的包。只支持当前 xdotter 已支持的 Linux x86_64。当前机制不会自动把四个原始技能的私有案例合并进公开技能；完整快照可在包的 `skills/` 下查看。

## 隔离验证

```bash
./scripts/docker-build-test.sh
docker run --rm --network none --env DOTFILES_DOCKER_TEST=1 \
  --mount "type=bind,src=$PWD,dst=/opt/dotfiles,readonly" \
  dotfiles-test:local bash tests/skills-docker.sh
```

测试覆盖公共部署、重复、doctor、卸载、已有目录保护，以及私有导出/导入、凭据过滤、dry-run 与篡改拒绝。不会部署到宿主机。

2026-12-02：上述隔离测试、实际四技能迁移包的两次导入及公共 doctor 均通过；原有 39 项测试、Docker 构建中的 ShellCheck、56 份文档链接检查和三个 skill 格式检查通过。本轮未重新执行完整 workstation 工具联网安装。
