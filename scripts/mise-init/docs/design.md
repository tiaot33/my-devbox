# 设计说明：为什么这样组织 `mise-init`

本文解释 `mise-init` 背后的三个关键架构取舍。如果你只是想装机或查日常用法，请直接看 [`README.md`](../README.md) 或 [`guides.md`](./guides.md)。

---

## 1. 为什么只用 `mise` 一套工具，不引入 `chezmoi` / `stow` / `nix`？

传统跨平台装机方案通常需要把三四套工具拼在一起：`Homebrew / APT` 管系统包、`mise / asdf / nvm` 管语言版本、`chezmoi / stow` 管 dotfiles、再手写一套 `launchctl / systemctl` 脚本管服务。每多引入一层工具，新机器引导时的“鸡生蛋”顺序、模板语法和状态排查命令就翻一倍。

从 `2026.7` 到 `2026.11`，`mise` 原生补齐了 `[bootstrap.packages]`、`[dotfiles]`（支持 `symlink`、Tera `template` 与单行 `line` 编辑）、`[bootstrap.services]`（自动映射 macOS `LaunchAgent` 与 Linux `systemd`）以及 `[bootstrap.settings.macos]`。`install.sh` 统一通过官方脚本 `https://mise.run` 将 `mise` 安装到 `~/.local/bin/mise`（不走 Homebrew 或 APT 包管理器，从而保留原生 `mise self-update` 能力），再由它自带的声明式原语收敛全部四件事，把外部依赖和自定义胶水脚本降到最低。

---

## 2. 为什么拆成 `OS × 角色` 两层，且把 `config.toml` 加入 `.gitignore`？

如果直接按三台机器写三份独立配置（`personal-mac.toml`、`work-mac.toml`、`linux-server.toml`），很快会遇到两个问题：

1. **两台 Mac 的配置大量重复**：触控板三指拖移、Finder 偏好、Zsh 插件、Ghostty 终端、通用效率 Cask 以及 `opencli` 在个人 Mac 和公司 Mac 上完全一致，复制两份必然在后续演进中漂移。
2. **日常随手装工具会弄脏 Git 仓库**：`mise use -g claude` 默认改写 `~/.config/mise/config.toml`。如果这个文件受 Git 跟踪，每台机器选装不同的 Coding Agents 就会导致本地长期处于 dirty 状态，阻塞后续 `git pull --ff-only` 同步。

为此，`mise-init` 利用 `miserc.toml` 的 `env_conf_d = true` 与 `[env_sets]` 做了两个隔离：

- **横向正交叠加**：把公共 CLI 沉到 `00-base.toml`，操作系统差异放在 `10-os.{mac,linux}.toml`，身份与场景差异放在 `20-role.{personal,work,server}.toml`。装机时 `--save-env` 把组合名写入本地未跟踪的 `miserc.local.toml`，日常命令无需再关心当前机器是哪个角色。
- **读写分离**：共享规则只写进 `conf.d/*.toml`（受 Git 跟踪），根目录的 `config.toml` 列入 `.gitignore` 专供本机 `mise use -g` 自由读写；涉密变量（如公司邮箱）则通过 `prompt` 存在 `$MISE_STATE_DIR` 或写进 `*.local.toml`，从根源上杜绝公开仓库泄密和合并冲突。

---

## 3. 为什么跨平台 CLI 优先放 `[tools]`，唯独少数包留给 Homebrew / APT？

在旧方案中，Linux 用 `mise [tools]` 装 `ripgrep`、`fd`、`lazygit`、`jq`，而 Mac 用 `brew` 装同一批工具——结果同一个 CLI 要在两处维护，且 Homebrew 更新和编译耗时远高于直接拉取预编译二进制。

因此现在的分流原则只有一条：**凡是上游提供跨平台静态/预编译二进制的用户态工具，一律进 `00-base.toml` 的 `[tools]`**；系统包管理器只做 `[tools]` 做不到的事：

- **macOS (`brew` / `brew-cask` + 官方直装)**：Homebrew 负责常规桌面应用、字体、QuickLook 插件、与系统耦合的工具（如 `git-lfs`），以及上游不提供 `darwin/arm64` 预编译二进制的 CLI（`btop`、`eza`）；而自带自更新机制或不在 Cask 源中的软件（`mole`、`ChatGPT.app`、`magpie`、`Visual Studio Code`、`Obsidian`、`Figma`）则在缺失时走官方脚本/安装包直装一次，避免 `brew upgrade` 与软件自更新互相覆盖。
- **Linux (`apt`)**：只负责 C 编译工具链、系统库头文件（`libssl-dev` 等，供原生扩展编译）、基础网络排障命令以及系统级守护服务（如 `unattended-upgrades`），绝不用旧版 APT 源去装需要紧跟上游版本的现代开发工具。
