# 参考手册

本文档列出 `mise-init` 的命令行参数、环境变量、任务、场景分层、镜像源及受管文件的完整定义。

---

## 1. `install.sh` 接口参考

路径：[`scripts/mise-init/install.sh`](../install.sh)

### 命令行参数

| 参数 | 类型 | 默认值 | 说明 |
| :--- | :--- | :--- | :--- |
| `-p, --profile <NAME>` | `mac-personal` \| `mac-work` \| `linux-server` | Linux 默认 `linux-server`；macOS 交互式询问（默认 `1: mac-personal`） | 指定装机场景。非交互环境下在 macOS 未传此参数且未设 `MISE_INIT_PROFILE` 时以退出码 `1` 报错退出；操作系统与场景不匹配时报错退出。 |
| `--agents <IDS>` | 逗号或空格分隔字符串 | 未设置（交互式询问；非交互跳过） | 指定装机时一并安装的 Coding Agent ID、编号、`all` 或 `none`。 |
| `--no-agents` | 布尔标志 | 关闭 | 明确跳过 Coding Agents 询问与安装（等价于 `--agents none`）。 |
| `-n, --dry-run` | 布尔标志 | 关闭 | 仅以 `MISE_CONFIG_DIR` 指向源目录执行 `mise bootstrap --dry-run --force-dotfiles`，不改动 `~/.config/mise` 或系统状态。不支持无本地克隆的远程管道模式。 |
| `-h, --help` | 布尔标志 | 关闭 | 打印用法说明并退出（退出码 `0`）。 |

### 环境变量

| 变量名 | 默认值 | 说明 |
| :--- | :--- | :--- |
| `MISE_INIT_PROFILE` | 空 | 等同于 `--profile`，优先级低于命令行 `--profile`。 |
| `DEVBOX_AGENTS` | 空 | 等同于 `--agents`，优先级低于命令行 `--agents` / `--no-agents`。 |
| `DEVBOX_REPO_URL` | `https://github.com/tiaot33/my-devbox.git` | 远程无本地仓库运行时克隆的 Git 地址。 |
| `MISE_INSTALL_URL` | `https://mise.run` | 安装或升级 `~/.local/bin/mise` 时使用的官方安装脚本地址（强制指定 `MISE_INSTALL_PATH="$HOME/.local/bin/mise"`，不复用 Homebrew/APT 安装的 `mise`，以保证 `mise self-update` 可用）。 |
| `MISE_MIN_VERSION` | `2026.10.0` | 最低要求的 `mise` 版本；低于该版本时自动执行升级（`--dry-run` 下报错退出）。 |

---

## 2. `install-agents.sh` 与预设 Coding Agents 目录

路径：[`scripts/mise-init/install-agents.sh`](../install-agents.sh)

### 命令行参数

| 参数 | 说明 |
| :--- | :--- |
| `--agents <IDS>` | 安装指定 ID 或菜单编号（逗号/空格分隔，`all`=全部，`none`=不装）；无法识别时以退出码 `2` 退出。 |
| `--no-agents` | 不安装任何 Coding Agent 并退出。 |
| `--force` | 向 `mise use -g` 透传 `--force`（对 `cursor` 则强制重跑官方安装脚本）。 |
| `--list` | 向 `stderr` 打印预设目录与当前机器安装状态后退出。 |
| `--prompt` | 仅交互式询问（或校验 `--agents`），向 `stdout` 输出解析后的 ID 列表，不执行安装。 |
| `-h, --help` | 打印帮助并退出。 |

### Coding Agents 预设目录

| 编号 | `id` | 名称 | 可执行命令 | 安装方式 | 实际包名 / 来源 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `1` | `pi` | Pi | `pi` | `mise use -g` | `pi` |
| `2` | `omp` | Oh My Pi | `omp` | `mise use -g` | `omp`（`[tool_alias]` → `github:can1357/oh-my-pi`） |
| `3` | `claude` | Claude Code | `claude` | `mise use -g` | `claude` |
| `4` | `codex` | Codex CLI | `codex` | `mise use -g` | `npm:@openai/codex` |
| `5` | `kimi` | Kimi Code | `kimi` | `mise use -g` | `kimi`（`[tool_alias]` → `npm:@moonshot-ai/kimi-code`） |
| `6` | `opencode` | OpenCode | `opencode` | `mise use -g` | `opencode` |
| `7` | `cursor` | Cursor CLI | `cursor-agent` | 官方安装脚本 | `https://cursor.com/install`（后续用 `cursor-agent update`） |
| `8` | `antigravity-cli` | Antigravity CLI | `agy` | `mise use -g` | `antigravity-cli` |
| `9` | `grok` | Grok Build | `grok` | `mise use -g` | `grok` |

---

## 3. 工作站全局任务（`mise run <task>`）

定义于 [`conf.d/00-base.toml`](../conf.d/00-base.toml)：

| 任务名 | 执行内容 |
| :--- | :--- |
| `bootstrap` | 执行 `bootstrap-extras.sh`（被 `mise bootstrap` 的 `task` 阶段自动调用）：创建私有 shell 占位文件；在 macOS 下通过官方渠道按需安装 `mole`、`ChatGPT.app`、`magpie`、`Visual Studio Code`、`Obsidian`、`Figma`；在 Linux 下幂等安装 `ble.sh`、ComicShannsMono Nerd Font 与 `try`。 |
| `doctor` | 依次运行 `mise doctor` 与 `mise bootstrap status --missing`，任一失败则返回非零退出码。 |
| `sync` | 若 `~/.config/mise` 指向 Git 仓库则先 `git pull --ff-only`，随后执行 `mise bootstrap --yes --update`。 |
| `update` | 执行 `mise bootstrap --yes --self-update --update --upgrade`（升级 `mise`、系统包与全局工具）。 |

---

## 4. 场景分层与模板变量

### 场景与 `conf.d` 加载顺序

定义于 [`miserc.toml`](../miserc.toml)（`env_conf_d = true`）：

| 场景名 (`-E` / `--profile`) | `env_sets` 展开值 | 按序加载的配置文件（后者覆盖前者同名键） |
| :--- | :--- | :--- |
| `mac-personal` | `["mac", "personal"]` | `00-base.toml` → `10-os.mac.toml` → `20-role.personal.toml` |
| `mac-work` | `["mac", "work"]` | `00-base.toml` → `10-os.mac.toml` → `20-role.work.toml` |
| `linux-server` | `["linux", "server"]` | `00-base.toml` → `10-os.linux.toml` → `20-role.server.toml` |

### `[vars]` 模板变量（供 `dotfiles/common/gitconfig.tmpl` 渲染）

| 变量名 | `00-base` 默认值 | `mac-personal` | `mac-work` | `linux-server` | 说明 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `git_name` | `"tiaot33"` | `"tiaot33"` | 交互式 `prompt`（默认 `"tiaot33"`） | `"tiaot33"` | Git `user.name` |
| `git_email` | `"41857387+tiaot33@users.noreply.github.com"` | 同默认 | 交互式 `prompt`（默认 `"work@company.local"`） | 同默认 | Git `user.email` |
| `git_signingkey` | `""` | `""` | `""` | `""` | 非空时写入 `user.signingkey` 并开启 `commit.gpgsign = true` |
| `git_https_insteadof_ssh` | `"false"` | `"true"` | `"false"` | `"false"` | 为 `"true"` 时将 GitHub / GitLab / Bitbucket 的 SSH 地址重写为 HTTPS |

---

## 5. 默认镜像源参考

所有镜像源环境变量在 `install.sh` 中均支持外部同名环境变量覆盖：

| 变量名 / 配置项 | 生效范围 | 默认值 |
| :--- | :--- | :--- |
| `npm_config_registry` | 全场景 (`00-base.toml` `[env]` + `install.sh`) | `https://registry.npmmirror.com` |
| `YARN_NPM_REGISTRY_SERVER` | 全场景 (`00-base.toml` `[env]` + `install.sh`) | `https://registry.npmmirror.com` |
| `~/.npmrc` (`line:registry`) | 全场景 (`00-base.toml` `[dotfiles]`) | `registry=https://registry.npmmirror.com` |
| `HOMEBREW_API_DOMAIN` | macOS (`10-os.mac.toml` + `zshrc.generated` + `install.sh`) | `https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles/api` |
| `HOMEBREW_BOTTLE_DOMAIN` | macOS（同上） | `https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles` |
| `HOMEBREW_BREW_GIT_REMOTE` | macOS（同上） | `https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/brew.git` |
| `HOMEBREW_CORE_GIT_REMOTE` | macOS（同上） | `https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/homebrew-core.git` |
| `HOMEBREW_PIP_INDEX_URL` | macOS（同上） | `https://pypi.tuna.tsinghua.edu.cn/simple` |
| `HF_ENDPOINT` | 仅 `mac-personal` (`20-role.personal.toml`) | `https://hf-mirror.com` |

---

## 6. 文件路径映射表

### 受管文件（由 `mise bootstrap` 部署）

| 目标路径 | 模式 | 所属层 | 源文件 / 内容 |
| :--- | :--- | :--- | :--- |
| `~/.gitconfig` | `template` | `00-base` | `dotfiles/common/gitconfig.tmpl` |
| `~/.npmrc` | `line` (`registry`) | `00-base` | `registry=https://registry.npmmirror.com` |
| `~/.gitignore_global` | `symlink` | `00-base` | `dotfiles/common/gitignore_global` |
| `~/.editorconfig` | `symlink` | `00-base` | `dotfiles/common/editorconfig` |
| `~/.tmux.conf` | `symlink` | `00-base` | `dotfiles/common/tmux.conf` |
| `~/.vimrc` | `symlink` | `00-base` | `dotfiles/common/vimrc` |
| `~/.config/shell/aliases.sh` | `symlink` | `00-base` | `dotfiles/common/shell/aliases.sh` |
| `~/.atuin/config.toml` | `symlink` | `00-base` | `dotfiles/common/atuin/config.toml` |
| `~/.config/lazygit/config.yml` | `symlink` | `00-base` | `dotfiles/common/lazygit/config.yml` |
| `~/.zshenv` | `line` × 2 + `shims` | `10-os.mac` | `~/.local/bin` PATH、`secrets.sh` 加载、`mise activate zsh --shims` |
| `~/.zprofile` | `shims` | `10-os.mac` | `mise activate zsh --shims` |
| `~/.zshrc` | `line` + `activate` | `10-os.mac` | 加载 `~/.zshrc.generated` + `mise activate zsh` |
| `~/.zshrc.generated` | `symlink` | `10-os.mac` | `dotfiles/mac/zshrc.generated` |
| `~/Library/Application Support/com.mitchellh.ghostty/config` | `symlink` | `10-os.mac` | `dotfiles/mac/ghostty/config` |
| `~/.bashrc` | `line` + `activate` | `10-os.linux` | 加载 `~/.bashrc.generated` + `mise activate bash` |
| `~/.bashrc.generated` | `symlink` | `10-os.linux` | `dotfiles/linux/bashrc.generated` |
| `~/.blerc` | `symlink` | `10-os.linux` | `dotfiles/linux/blerc` |
| `~/.inputrc` | `symlink` | `10-os.linux` | `dotfiles/linux/inputrc` |
| `~/.config/nvim/init.vim` | `symlink` | `10-os.linux` | `dotfiles/linux/nvim/init.vim` |
| `~/.config/starship.toml` | `symlink` | `10-os.linux` | `dotfiles/common/starship.toml` |
| `/etc/apt/apt.conf.d/20auto-upgrades` | 系统文件 (`0644`) | `10-os.linux` | 开启 APT 自动安全更新 |

### 本机私有文件（永不进入 Git）

| 路径 | 创建时机 | 用途 |
| :--- | :--- | :--- |
| `~/.config/mise/config.toml` | `install.sh` 缺失时创建（已 `.gitignore`） | 存放本机 `mise use -g` 安装的 Coding Agents 与单机工具 |
| `~/.config/mise/miserc.local.toml` | `--save-env` 自动写入（已 `.gitignore`） | 记录当前机器所属场景（如 `env = ["mac", "personal"]`） |
| `~/.config/mise/conf.d/*.local.toml` | 用户按需新建（已 `.gitignore`） | 单机私有 `mise` 配置覆盖（如公司内网 npm 私服） |
| `~/.config/shell/secrets.sh` | `bootstrap-extras.sh` 缺失时创建（`0600`） | 存放 API Keys / Tokens |
| `~/.config/shell/local.sh` | `bootstrap-extras.sh` 缺失时创建 | 存放单机 alias、代理与环境变量 |
| `~/.config/shell/functions.sh` | `bootstrap-extras.sh` 缺失时创建 | 存放单机自定义 Shell 函数 |
| `~/.gitconfig.local` | 用户按需新建 | 被 `~/.gitconfig` 自动 `[include]`，存放本机私有 Git 配置 |

---

## 7. 各层预装软件与服务清单

| 层级 | `[tools]`（`mise` 托管） | `[bootstrap.packages]`（系统包 / Cask） | `[bootstrap.services]` |
| :--- | :--- | :--- | :--- |
| **`00-base`** | `node` (`lts`), `pnpm`, `yarn`, `typescript`, `tsx`, `eslint`, `prettier`, `ctx7`, `python`, `uv`, `ruff`, `go`, `gopls`, `goimports`, `staticcheck`, `bun`, `deno`, `jq`, `yq`, `xh`, `bat`, `fd`, `ripgrep`, `fzf`, `dust`, `duf`, `delta`, `hunk`, `lazygit`, `gh`, `gibo`, `zoxide`, `atuin`, `neovim`, `direnv`, `shellcheck`, `shfmt`, `fastfetch`, `glow`, `yazi`, `herdr`, `usage` | — | — |
| **`10-os.mac`** | `opencli` (`npm:@jackwener/opencli`), `opencli-mcp` (`npm:opencli-mcp`) | `brew`: `btop`, `eza`, `git-lfs`, `tree`, `wget`, `adembc/tap/lazyssh`<br>`brew-cask`: `1password-cli`, `dbeaver-community`, `drawio`, `font-comic-shanns-mono-nerd-font`, `font-lxgw-wenkai`, `ghostty`, `iina`, `jetbrains-toolbox`, `maccy`, `markdown-preview`, `mos`, `qlcolorcode`, `qlmarkdown`, `qlstephen`, `quicklook-csv`, `quicklook-pfm`, `quicklook-video`, `quicklookase`, `reqable`, `stats`, `sublime-text`, `typora` | — |
| **`10-os.linux`** | `eza`, `btop`, `carapace`, `starship`, `dlv`, `air` | `apt`: 编译链 (`build-essential`, `cmake`, `pkg-config`, `lib*-dev`), 基础与网络排障 (`curl`, `wget`, `git`, `tmux`, `vim`, `htop`, `ncdu`, `rsync`, `iproute2`, `dnsutils`, `strace`, `mtr-tiny`, `ruby`, `unattended-upgrades` 等) | `unattended-upgrades` (`running`, `enabled`) |
| **`20-role.personal`** | `pypi:frida-tools`, `wails3` (`3.0.0-beta.25`), `npm:defuddle`, `npm:knap` | `brew`: `hf`, `tiger-vnc`, `yt-dlp`<br>`brew-cask`: `android-platform-tools`, `crisp`, `homebrew-app`, `jlcodes99/cockpit-tools/cockpit-tools`, `xcodes-app` | 预留用户服务与 `launchd` 模板 |
| **`20-role.work`** | `npm:@schpet/linear-cli` | 预留办公 Cask 槽位 | 预留内网代理服务槽位 |
| **`20-role.server`** | `yt-dlp` | — | `ssh` (`running`, `enabled`)；预留 `systemd --user` 模板 |

### macOS 官方直装清单（`bootstrap-extras.sh`，个人 Mac 与公司 Mac 共用）

仅当目标应用或命令不存在时下载安装，后续升级由各软件内置更新器（如 `mo update`、Sparkle、ShipIt）负责：

| 软件 | 检测条件 | 官方安装来源 | 附带 CLI (`~/.local/bin/`) |
| :--- | :--- | :--- | :--- |
| **Mole** | `mole` 命令或 `~/.local/bin/mole` | 官方脚本 `https://raw.githubusercontent.com/tw93/mole/main/install.sh --prefix ~/.local/bin` | `mole` / `mo` |
| **ChatGPT** | `ChatGPT.app` | OpenAI 官方 Sparkle `appcast.xml` / `appcast-x64.xml` 最新 ZIP | — |
| **Magpie** | `magpie.app` | 官方脚本 `https://usemagpie.ai/install.sh`（含 SHA-256 校验） | `magpie` |
| **Visual Studio Code** | `Visual Studio Code.app` | `https://update.code.visualstudio.com/latest/darwin{-arm64,}/stable` | `code` |
| **Obsidian** | `Obsidian.app` | 官方 `desktop-releases.json` 指向的最新 GitHub Release Universal DMG | `obsidian` |
| **Figma** | `Figma.app` | `https://desktop.figma.com/mac{-arm,}/Figma.zip` | — |
