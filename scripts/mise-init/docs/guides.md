# 操作指南

面向已完成初始化、需要完成具体日常操作或定制配置的使用者。

## 目录

- [如何从已有 Mac 配置平滑迁移](#如何从已有-mac-配置平滑迁移)
- [如何日常同步配置与升级软件](#如何日常同步配置与升级软件)
- [如何增删软件、桌面应用或 Coding Agent](#如何增删软件桌面应用或-coding-agent)
- [如何存放 API Keys 与单机私有配置](#如何存放-api-keys-与单机私有配置)
- [如何新增或修改受管 Dotfiles](#如何新增或修改受管-dotfiles)
- [如何配置常驻守护服务（Services）](#如何配置常驻守护服务services)
- [如何在公司内网覆盖私有镜像源、代理或 Git 域名](#如何在公司内网覆盖私有镜像源代理或-git-域名)
- [如何修改公司 Git 邮箱或切换机器场景](#如何修改公司-git-邮箱或切换机器场景)

---

## 如何从已有 Mac 配置平滑迁移

1. **剥离 Shell 启动文件中的明文密钥**：检查 `~/.zshenv`、`~/.zshrc` 中是否硬编码了 `OPENAI_API_KEY`、`XAI_API_KEY` 等凭据。若有，先剪切到 `~/.config/shell/secrets.sh` 并锁紧权限：
   ```bash
   mkdir -p ~/.config/shell
   umask 077 && touch ~/.config/shell/secrets.sh
   chmod 600 ~/.config/shell/secrets.sh
   ```
2. **预览将发生的变更**：
   ```bash
   bash scripts/mise-init/install.sh --profile mac-personal --dry-run
   ```
3. **执行切换（可在命令行直接勾选本机需要的 Coding Agents）**：
   ```bash
   bash scripts/mise-init/install.sh --profile mac-personal --agents claude,codex,pi,antigravity-cli,grok
   ```
   原有的 `~/.config/mise` 会自动移至 `~/.config/mise.bak.<时间戳>`。
   - `/Applications` 下已存在的原生安装应用（`ChatGPT.app`、`magpie.app`、`Visual Studio Code.app`、`Obsidian.app`、`Figma.app`）会自动识别跳过，不会重复下载或覆盖。
   - 若某些现存应用（如 `Sublime Text.app`、`Typora.app`）之前是手动拖进 `/Applications` 而非 Homebrew 安装，首次切换报应用已存在时，可执行 `brew install --cask --adopt <cask名>` 纳管到 Homebrew。
4. **补回仅限本机使用的特殊工具（如有）**：对照备份目录中的 `config.toml`，若有个别不打算放进公共仓库的单机工具，直接运行 `mise use -g <tool>` 补回即可。
5. **导入原有 Shell 历史并核对旧版 Atuin 配置（如有）**：
   - 首次启用 Atuin 后，在新开的交互式终端中执行 `atuin import auto`（macOS Zsh 也可执行 `HISTFILE="$HOME/.zsh_history" atuin import zsh`），将已有历史导入 SQLite。
   - Atuin `v18.25+` 主配置位于 `~/.atuin/config.toml`（高于旧版 `~/.config/atuin/config.toml`）。若旧机器（如早期 `devbox-init` 部署的 Linux）未手改过旧文件，`bootstrap-extras.sh` 会自动清理重复旧文件；若曾手改过 `sync_address`、`db_path` 或 `history_filter`，脚本会保留原文件并提示你手动迁入新配置。

---

## 如何日常同步配置与升级软件

装机时已通过 `--save-env` 记住本机场景，日常无需再传 `-E` 或重跑 `install.sh`：

- **别人或自己在另一台机器改了仓库配置，拉取并应用到本机**：
  ```bash
  mise run sync
  ```
- **升级 `mise` 自身、仓库配置、Homebrew/APT 包以及所有未锁版本的全局工具**（已在 `conf.d/*.toml` 锁死精确版本的 `go`/`node`/`python` 等重型运行时不会被重下）：
  ```bash
  mise run update
  ```
- **按需升级某个已锁精确版本的重型运行时（如 `go`）**：先查最新版本 `mise latest go`，修改对应 `conf.d/*.toml` 中的版本号后再执行 `mise install go`。
- **只升级某一个 `latest` 工具（如 `claude`）**：
  ```bash
  mise upgrade claude
  ```
- **先看本机有哪些配置漂移而不实际改动**：
  ```bash
  mise bootstrap status
  mise bootstrap plan
  ```

---

## 如何增删软件、桌面应用或 Coding Agent

根据软件的适用范围选择对应位置：

- **只装在这台机器上（如 Coding Agents、临时测试工具）**：
  ```bash
  mise use -g claude codex pi     # 安装并写入被 gitignore 的 ~/.config/mise/config.toml
  mise unuse -g claude            # 从本机移除
  ```
- **三端所有机器都要用的跨平台 CLI / 语言工具**：编辑 [`conf.d/00-base.toml`](../conf.d/00-base.toml) 的 `[tools]`，提交 Git 后各机器执行 `mise run sync`。
  > 注意：先在 macOS 跑一次 `mise install <tool> --dry-run` 确认上游提供 `darwin/arm64` 预编译包；若仅提供 Linux 包（如 `btop`、`eza`），则 Linux 放 `10-os.linux.toml` 的 `[tools]`，macOS 放 `10-os.mac.toml` 的 `brew:*`。
- **个人 Mac 与公司 Mac 都要用的桌面应用 / 字体**：加入 [`conf.d/10-os.mac.toml`](../conf.d/10-os.mac.toml) 的 `[bootstrap.packages]`（前缀 `brew-cask:` 或 `brew:`）。
- **仅个人 Mac / 仅公司 Mac / 仅 Linux 开发机使用的包**：分别加入 [`20-role.personal.toml`](../conf.d/20-role.personal.toml)、[`20-role.work.toml`](../conf.d/20-role.work.toml) 或 [`20-role.server.toml`](../conf.d/20-role.server.toml)，然后执行 `mise bootstrap --yes --only packages,tools`。

---

## 如何存放 API Keys 与单机私有配置

直接写入以下文件，它们默认由交互式 Shell（及 macOS `~/.zshenv`）自动加载，且**不会进入 Git**：

- **敏感凭据（API Keys / Tokens）**：写入 `~/.config/shell/secrets.sh`（权限保持 `0600`）。
- **单机 alias 或环境变量**：写入 `~/.config/shell/local.sh`。
- **单机自定义 Shell 函数**：写入 `~/.config/shell/functions.sh`。

---

## 如何新增或修改受管 Dotfiles

1. 将源配置文件放入 `dotfiles/common/`（三端共用）、`dotfiles/mac/` 或 `dotfiles/linux/`。
2. 在对应层的 `conf.d/*.toml` 的 `[dotfiles]` 段按文件特性声明（`source` 相对 `conf.d/` 目录解析，统一以 `../dotfiles/` 开头）：
   - **静态配置文件或目录（推荐）**：用 `mode = "symlink"`，本地修改即直接反映到 Git 工作区：
     ```toml
     "~/.config/yazi/yazi.toml" = { source = "../dotfiles/common/yazi/yazi.toml", mode = "symlink" }
     ```
   - **需要按场景替换变量的文件**：用 `mode = "template"`，在模板内通过 `{{ vars.xxx }}` 或 `{% if os() == "macos" %}` 渲染。
   - **只往软件自带配置文件里确保存在某一行（不覆盖其余内容）**：用 `line`：
     ```toml
     "~/.npmrc/registry" = { line = "registry=https://registry.npmmirror.com" }
     ```
   - **运行时会被 GUI 软件频繁改写状态的配置文件**：不要用 `symlink`（会持续弄脏 Git），改用 `mode = "copy"` 或通过 `[bootstrap.settings.macos]` 声明。
3. 应用并验证：
   ```bash
   mise dot diff     # 先查看 diff
   mise dot apply    # 应用变更
   ```

---

## 如何配置常驻守护服务（Services）

不要混用 `brew services`，统一在对应 `conf.d/*.toml` 中声明，然后运行 `mise bootstrap services apply`：

- **跨平台用户级服务**（macOS 自动生成 `~/Library/LaunchAgents/dev.mise.<name>.plist`，Linux 自动生成 `~/.config/systemd/user/<name>.service`）：
  ```toml
  [bootstrap.services.my-daemon]
  scope = "user"
  command = "opencli-mcp --serve"
  requires_tools = true   # 若命令来自 mise [tools]，设为 true 确保装完工具后再启动
  enabled = true
  state = "running"
  ```
- **需要 macOS 专属 `launchd` 参数时**（写在 `10-os.mac.toml` 或 `20-role.personal.toml`）：
  ```toml
  [bootstrap.macos.launchd.agents.cua-driver]
  program = "/Applications/CuaDriver.app/Contents/MacOS/cua-driver"
  args = ["serve"]
  run_at_load = true
  keep_alive = true
  ```
  应用并查看状态：`mise bootstrap macos launchd-agents apply` / `status`。
- **Linux 系统级已有服务（如 `docker`、`tailscaled`）**（写在 `10-os.linux.toml` 或 `20-role.server.toml`）：
  ```toml
  [bootstrap.services.docker]
  enabled = true
  state = "running"
  ```

---

## 如何在公司内网覆盖私有镜像源、代理或 Git 域名

为了不把公司内网域名、私服地址提交到公开 GitHub 仓库，全部使用**本机忽略文件**覆盖：

- **公司私有 npm 源或 `@corp` scope**：
  - 只加私有 scope：直接在 `~/.npmrc` 追加 `@corp:registry=https://npm.corp.internal/`（不会与受管的 `registry=` 行冲突）。
  - 替换全局默认 npm 源：新建 `~/.config/mise/conf.d/99-work.local.toml`（已被 `.gitignore` 忽略）：
    ```toml
    [env]
    npm_config_registry = "https://npm.corp.internal"
    YARN_NPM_REGISTRY_SERVER = "https://npm.corp.internal"

    [dotfiles]
    "~/.npmrc/registry" = { line = "registry=https://npm.corp.internal" }
    ```
    随后运行 `mise dot apply`。
- **公司内网 GitLab 域名重写或特殊签名**：直接编辑 `~/.gitconfig.local`（`~/.gitconfig` 末尾已自动 `[include]` 该文件）。
- **公司终端 HTTP 代理**：写入 `~/.config/shell/local.sh`。

---

## 如何修改公司 Git 邮箱或切换机器场景

- **重新输入 `mac-work` 的交互式变量（如换了公司邮箱）**：
  删除 `$HOME/.local/state/mise` 下保存的对应缓存，或在 `~/.config/mise/conf.d/99-work.local.toml` 中显式写入：
  ```toml
  [vars]
  git_email = "new.name@company.com"
  ```
  再执行 `mise dot apply --force`。
- **切换整机场景（例如将 `mac-personal` 切换为 `mac-work`）**：
  ```bash
  mise -E mac-work bootstrap --save-env --prompt-vars
  ```
