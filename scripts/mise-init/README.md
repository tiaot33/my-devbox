# mise-init

一条命令把干净的 **个人 Mac**、**公司 Mac** 或 **Linux 开发服务器** 初始化为统一的日常工作站。

基于 [`mise`](https://mise.jdx.dev/)（`>= 2026.10.0`）原生能力，不依赖 `chezmoi`、`stow` 或 `ansible`，一套配置同时接管：系统包与桌面应用（Homebrew / APT）、语言工具链与现代 CLI、Dotfiles 与软件配置、常驻服务（LaunchAgent / systemd）以及国内镜像源（清华 TUNA + npmmirror）。

- **当前状态**：可用（macOS 端已实机验证；Linux 端继承自 [`devbox-init`](../devbox-init/README.md) 基线）。
- **支持环境**：
  - **macOS**：Apple Silicon / Intel，以普通用户运行（缺失 Homebrew 时会自动安装，`mise` 统一通过官方脚本 `https://mise.run` 装入 `~/.local/bin/mise`）。
  - **Linux**：Debian 11+ / Ubuntu 20.04+（x86_64 / aarch64），具备 `root` 或 `sudo` 权限（`mise` 同样通过官方脚本装入目标用户的 `~/.local/bin/mise`）。

## 运行前须知（本机改动说明）

执行正式安装会对目标机器做以下改动：

- **备份并接管 `~/.config/mise`**：原有目录若存在，会自动重命名为 `~/.config/mise.bak.<时间戳>`，再软链到本配置目录。
- **覆盖或软链受管配置**：接管 `~/.gitconfig`、`~/.gitignore_global`、`~/.tmux.conf`、`~/.vimrc`、`~/.config/lazygit/config.yml` 等文件；向 `~/.npmrc`、`~/.zshrc` / `~/.bashrc` 追加受管行（保留原有其他配置行）。
- **macOS 系统偏好（仅 Mac）**：开启触控板轻点点按与三指拖移、关闭“自然滚动”（改为传统滚轮方向）、Finder 默认列表视图并显示隐藏文件与扩展名。
- **Linux 系统设置（仅 Linux）**：目标用户登录 Shell 设为 `/bin/bash`（配 `ble.sh`），启用 `unattended-upgrades` 自动安全更新并生成 `en_US.UTF-8`。

## 快速开始

### 1. 执行初始化

**如果本仓库已在本地磁盘（可先 `--dry-run` 预览变更，零副作用）：**

```bash
# 先预览变更计划（macOS 传 mac-personal 或 mac-work；Linux 传 linux-server）
bash scripts/mise-init/install.sh --profile mac-personal --dry-run

# 确认无误后正式执行
bash scripts/mise-init/install.sh --profile mac-personal
```

**如果是干净新机器（远程下载执行）：**

```bash
# 个人 Mac（公司 Mac 将 mac-personal 改为 mac-work）
tmp="$(mktemp)" && curl -fsSL https://raw.githubusercontent.com/tiaot33/my-devbox/main/scripts/mise-init/install.sh -o "$tmp" && bash "$tmp" --profile mac-personal && rm -f "$tmp"

# Linux 开发服务器（先确保有 curl 或用 apt-get install -y curl）
tmp="$(mktemp)" && curl -fsSL https://raw.githubusercontent.com/tiaot33/my-devbox/main/scripts/mise-init/install.sh -o "$tmp" && sudo bash "$tmp" --profile linux-server && rm -f "$tmp"
```

运行过程中会先弹出可选 Coding Agents 菜单（直接回车表示一个都不装；`mac-work` 还会提示输入公司 Git 邮箱并仅保存在本机状态目录），末尾打印 `✨ 系统初始化完成` 即表示成功。

### 2. 重新加载终端并验证

```bash
# macOS 执行:
exec zsh
# Linux 执行:
source ~/.bashrc
```

验证环境是否就绪：

```bash
mise ls
mise run doctor
```

预期看到已安装的语言运行时与 CLI 版本列表，且 `mise run doctor` 退出码为 `0`（无缺项报错）。

## 接下来看哪篇？

- **操作指南（解决具体任务）** → [`docs/guides.md`](./docs/guides.md)
  - 从旧配置迁移（含处理 API Keys）、日常同步与升级、按场景增删软件、新增 Dotfiles 或常驻服务、在公司内网覆盖私有源/代理。
- **参考手册（查参数与清单）** → [`docs/reference.md`](./docs/reference.md)
  - `install.sh` / `install-agents.sh` 全部参数与环境变量、5 个预设 Coding Agents ID、镜像源变量、受管文件与预装软件完整对照表。
- **设计说明（了解为什么这么分层）** → [`docs/design.md`](./docs/design.md)
  - 为什么采用 `OS × 角色` 正交分层、为什么把 `config.toml` 加入 `.gitignore`、以及 `[tools]` 与 Homebrew / APT 的边界划分。

## 问题反馈与维护

本包由 [@tiaot33](https://github.com/tiaot33) 在 [`my-devbox`](https://github.com/tiaot33/my-devbox) 仓库维护；遇到问题可在运行 `mise run doctor` 后提交 Issue。
