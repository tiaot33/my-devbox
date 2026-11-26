#!/usr/bin/env bash
# =============================================================================
# mise-init — 统一初始化个人 Mac / 公司 Mac / Linux 开发服务器
#
#   基于 mise 2026.10+ 原生能力统一接管：
#     - 系统包与 GUI 应用（Homebrew / Cask / APT）
#     - 语言工具链与跨平台现代 CLI（[tools]）
#     - Dotfiles 与软件配置（[dotfiles] symlink / template / line）
#     - 常驻守护服务与系统偏好（[bootstrap.services] / macOS defaults）
#
#   用法:
#     bash install.sh --profile mac-personal
#     bash install.sh --profile mac-work
#     bash install.sh --profile linux-server --agents claude,codex
#     bash install.sh --profile mac-personal --dry-run
# =============================================================================

set -euo pipefail

REPO_URL="${DEVBOX_REPO_URL:-https://github.com/tiaot33/my-devbox.git}"
MISE_INSTALL_URL="${MISE_INSTALL_URL:-https://mise.run}"
MISE_MIN_VERSION="${MISE_MIN_VERSION:-2026.10.0}"

# 默认开启 npmmirror 与 Homebrew 清华 TUNA 镜像源（外部传入同名环境变量可覆盖）
export npm_config_registry="${npm_config_registry:-https://registry.npmmirror.com}"
export YARN_NPM_REGISTRY_SERVER="${YARN_NPM_REGISTRY_SERVER:-https://registry.npmmirror.com}"
export HOMEBREW_API_DOMAIN="${HOMEBREW_API_DOMAIN:-https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles/api}"
export HOMEBREW_BOTTLE_DOMAIN="${HOMEBREW_BOTTLE_DOMAIN:-https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles}"
export HOMEBREW_BREW_GIT_REMOTE="${HOMEBREW_BREW_GIT_REMOTE:-https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/brew.git}"
export HOMEBREW_CORE_GIT_REMOTE="${HOMEBREW_CORE_GIT_REMOTE:-https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/homebrew-core.git}"
export HOMEBREW_PIP_INDEX_URL="${HOMEBREW_PIP_INDEX_URL:-https://pypi.tuna.tsinghua.edu.cn/simple}"

log()  { printf '\n\033[1;34m▶ %s\033[0m\n' "$*"; }
warn() { printf '  \033[1;33m⚠  %s\033[0m\n' "$*" >&2; }
step() { printf '  \033[36m▸ %s\033[0m\n' "$*"; }
ok()   { printf '  \033[32m✔ %s\033[0m\n' "$*"; }
die()  { printf '\033[1;31m✘ %s\033[0m\n' "$*" >&2; exit 1; }

usage() {
  cat <<'EOF'
用法:
  bash install.sh [--profile <场景>] [--agents <ids>|--no-agents] [--dry-run]

场景 (--profile / MISE_INIT_PROFILE):
  mac-personal    个人 Mac（mac + personal）
  mac-work        公司 Mac（mac + work，首次会提示填写公司 Git 邮箱并保存在本机状态目录）
  linux-server    Linux 无头开发服务器（linux + server，保留 bash + ble.sh）

远程一键:
  bash <(curl -fsSL https://raw.githubusercontent.com/tiaot33/my-devbox/main/scripts/mise-init/install.sh) --profile mac-personal

参数:
  -p, --profile NAME  指定装机场景（未传且在终端运行时会自动询问）
      --agents IDS    要安装的 coding agents（逗号分隔；all=全部；none=不装）
      --no-agents     明确不安装 coding agents
  -n, --dry-run       仅预览将执行的变更，不修改本机配置
  -h, --help          显示帮助
EOF
}

PROFILE="${MISE_INIT_PROFILE:-}"
AGENTS_SPEC=""
AGENTS_SPEC_SET=0
DRY_RUN=0

while [ "$#" -gt 0 ]; do
  case "$1" in
    -h|--help)
      usage
      exit 0
      ;;
    -p|--profile)
      [ "$#" -ge 2 ] || die "--profile 需要一个参数"
      PROFILE="$2"
      shift 2
      ;;
    --profile=*)
      PROFILE="${1#*=}"
      shift
      ;;
    --no-agents)
      AGENTS_SPEC="none"
      AGENTS_SPEC_SET=1
      shift
      ;;
    --agents)
      [ "$#" -ge 2 ] || die "--agents 需要一个参数"
      AGENTS_SPEC="$2"
      AGENTS_SPEC_SET=1
      shift 2
      ;;
    --agents=*)
      AGENTS_SPEC="${1#*=}"
      AGENTS_SPEC_SET=1
      shift
      ;;
    -n|--dry-run)
      DRY_RUN=1
      shift
      ;;
    *)
      die "未知参数: $1（使用 --help 查看用法）"
      ;;
  esac
done

if [ "$AGENTS_SPEC_SET" = 0 ] && [ -n "${DEVBOX_AGENTS+x}" ]; then
  AGENTS_SPEC="$DEVBOX_AGENTS"
  AGENTS_SPEC_SET=1
fi

OS_KERNEL="$(uname -s)"
case "$OS_KERNEL" in
  Darwin|Linux) ;;
  *) die "不支持的操作系统: ${OS_KERNEL}（仅支持 macOS 与 Linux）" ;;
esac

if [ "$OS_KERNEL" = "Darwin" ] && [ "$(id -u)" -eq 0 ]; then
  die "macOS 下请以普通用户运行本脚本（不要加 sudo，Homebrew 禁止以 root 运行）"
fi

# ── 选择场景 Profile ─────────────────────────────────────────────────────────

select_profile() {
  if [ -n "$PROFILE" ]; then
    return 0
  fi
  if [ "$OS_KERNEL" = "Linux" ]; then
    PROFILE="linux-server"
    return 0
  fi
  if [ -r /dev/tty ] || [ -t 0 ]; then
    printf '\n  请选择当前 Mac 的装机场景:\n' >&2
    printf '    1) mac-personal  个人 Mac（默认）\n' >&2
    printf '    2) mac-work      公司 Mac\n' >&2
    printf '  > ' >&2
    local reply=""
    if [ -r /dev/tty ]; then
      IFS= read -r reply < /dev/tty || true
    else
      IFS= read -r reply || true
    fi
    case "${reply:-1}" in
      1|mac-personal|personal) PROFILE="mac-personal" ;;
      2|mac-work|work)         PROFILE="mac-work" ;;
      *) die "无效场景选择: $reply" ;;
    esac
  else
    die "非交互环境请通过 --profile <mac-personal|mac-work|linux-server> 指定场景"
  fi
}

select_profile

case "$PROFILE" in
  mac-personal|mac-work)
    [ "$OS_KERNEL" = "Darwin" ] || die "场景 $PROFILE 仅适用于 macOS（当前系统: ${OS_KERNEL}）"
    ;;
  linux-server)
    [ "$OS_KERNEL" = "Linux" ] || die "场景 linux-server 仅适用于 Linux（当前系统: ${OS_KERNEL}）"
    ;;
  *)
    die "未知场景: ${PROFILE}（可选: mac-personal, mac-work, linux-server）"
    ;;
esac

# ── 目标用户解析（Linux 支持 root / sudo 调用） ──────────────────────────────

if [ "$(id -u)" -eq 0 ]; then
  SUDO=""
else
  SUDO="sudo"
fi

DISPATCHER="${SUDO_USER:-${USER:-$(id -un)}}"
if [ "$OS_KERNEL" = "Linux" ]; then
  id "$DISPATCHER" >/dev/null 2>&1 || DISPATCHER="$(id -un)"
  DISPATCHER_HOME="$(getent passwd "$DISPATCHER" | cut -d: -f6)"
  [ -n "$DISPATCHER_HOME" ] || DISPATCHER_HOME="$HOME"
else
  DISPATCHER="$(id -un)"
  DISPATCHER_HOME="$HOME"
fi

run_as_user() {
  if [ "$DISPATCHER" = "$(id -un)" ]; then
    bash -c "$1"
  else
    sudo -H -u "$DISPATCHER" bash -c "$1"
  fi
}

version_ge() {
  # 纯 awk 语义化版本比较（兼容 macOS BSD sort 无 -V 场景）
  awk -v a="$1" -v b="$2" 'BEGIN {
    na = split(a, va, "."); nb = split(b, vb, ".");
    n = (na > nb ? na : nb);
    for (i = 1; i <= n; i++) {
      xa = (i <= na ? va[i] + 0 : 0);
      xb = (i <= nb ? vb[i] + 0 : 0);
      if (xa > xb) exit 0;
      if (xa < xb) exit 1;
    }
    exit 0;
  }'
}

printf '\n\033[1;37m'
printf '  ╔══════════════════════════════════════════════════════╗\n'
printf '  ║  🛠️  mise-init 统一系统初始化 (%-19s) ║\n' "$PROFILE"
printf '  ╚══════════════════════════════════════════════════════╝\n'
printf '\033[0m'

log "📋 目标用户: $DISPATCHER ($DISPATCHER_HOME) | 场景: $PROFILE"

# ── 第 1 步：平台前置依赖（Linux: curl/git；macOS: Homebrew） ────────────────

if [ "$OS_KERNEL" = "Linux" ]; then
  export DEBIAN_FRONTEND=noninteractive
  export NEEDRESTART_MODE=a
  export APT_LISTCHANGES_FRONTEND=none
  # shellcheck disable=SC1091
  [ -r /etc/os-release ] && . /etc/os-release
  case "${ID:-}" in
    ubuntu|debian) ;;
    *) warn "当前系统 ${PRETTY_NAME:-unknown} 非 Debian/Ubuntu，APT 阶段可能不完整" ;;
  esac
  if [ "$DRY_RUN" = 0 ]; then
    log "📦 安装 Linux 基础前置包 (ca-certificates, curl, git)"
    [ -z "$SUDO" ] || command -v sudo >/dev/null 2>&1 || die "需要 root 或 sudo 权限安装基础包"
    $SUDO apt-get update
    $SUDO apt-get install -y --no-install-recommends ca-certificates curl git
    ok "基础依赖已就绪"
  fi
else
  log "🍺 检查 Homebrew"
  if [ -x /opt/homebrew/bin/brew ] || [ -x /usr/local/bin/brew ] || command -v brew >/dev/null 2>&1; then
    ok "Homebrew 已安装"
  elif [ "$DRY_RUN" = 1 ]; then
    step "[dry-run] 将安装 Homebrew"
  else
    step "未检测到 Homebrew，运行官方安装器 ..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    ok "Homebrew 安装完成"
  fi
fi

# ── 第 2 步：通过官方脚本安装或升级 ~/.local/bin/mise (>= 2026.10.0) ────────
# 强制认准 ~/.local/bin/mise（官方脚本安装版），不复用 Homebrew/APT 版 mise，
# 否则包管理器版会禁用 `mise self-update`，导致后续 `mise run update` 报错。

log "🧰 检查官方版 mise (~/.local/bin/mise, 要求 >= $MISE_MIN_VERSION)"
# shellcheck disable=SC2016
MISE_VER="$(run_as_user '
  [ -x "$HOME/.local/bin/mise" ] || exit 0
  "$HOME/.local/bin/mise" --version 2>/dev/null
' | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1 || true)"

if [ -n "$MISE_VER" ] && version_ge "$MISE_VER" "$MISE_MIN_VERSION"; then
  ok "官方版 mise $MISE_VER 已就绪 ($DISPATCHER_HOME/.local/bin/mise)"
elif [ "$DRY_RUN" = 1 ]; then
  step "[dry-run] 将通过官方脚本 $MISE_INSTALL_URL 安装/升级 ~/.local/bin/mise"
  # shellcheck disable=SC2016
  FALLBACK_VER="$(run_as_user 'export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
    command -v mise >/dev/null 2>&1 && mise --version 2>/dev/null' | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1 || true)"
  if [ -z "$FALLBACK_VER" ] || ! version_ge "$FALLBACK_VER" "$MISE_MIN_VERSION"; then
    die "当前机器无可用 mise >= $MISE_MIN_VERSION 供 --dry-run 预览，请去掉 --dry-run 直接由官方脚本安装"
  fi
else
  step "通过官方脚本 $MISE_INSTALL_URL 安装 mise -> $DISPATCHER_HOME/.local/bin/mise ..."
  run_as_user "mkdir -p \"\$HOME/.local/bin\"
    export MISE_INSTALL_PATH=\"\$HOME/.local/bin/mise\"
    curl --proto '=https' --tlsv1.2 -fsSL --retry 3 --retry-connrefused \"$MISE_INSTALL_URL\" | sh"
  ok "官方版 mise 已安装至 $DISPATCHER_HOME/.local/bin/mise"
fi

# ── 第 3 步：定位配置源（本地仓库优先，远程自动浅克隆到 ~/.local/src/my-devbox） ─

log "📁 解析配置源"
SRC=""
SCRIPT_PATH="${BASH_SOURCE[0]:-}"
if [ -n "$SCRIPT_PATH" ] && [ -f "$SCRIPT_PATH" ]; then
  SCRIPT_DIR="$(cd "$(dirname "$SCRIPT_PATH")" && pwd -P)"
  if [ -f "$SCRIPT_DIR/miserc.toml" ] && [ -d "$SCRIPT_DIR/conf.d" ]; then
    SRC="$SCRIPT_DIR"
    ok "使用本地配置目录: $SRC"
  fi
fi

if [ -z "$SRC" ]; then
  CLONE_DIR="$DISPATCHER_HOME/.local/src/my-devbox"
  [ "$DRY_RUN" = 0 ] || die "远程执行模式下不支持 --dry-run，请先 git clone 仓库到本地"
  step "同步仓库 $REPO_URL -> $CLONE_DIR ..."
  run_as_user "set -euo pipefail
    mkdir -p \"\$HOME/.local/src\"
    dir=\"\$HOME/.local/src/my-devbox\"
    if [ -d \"\$dir/.git\" ]; then
      git -C \"\$dir\" fetch --depth 1 origin
      git -C \"\$dir\" reset --hard origin/main
    else
      git -C \"\$dir\" clone --depth 1 $(printf '%q' "$REPO_URL") \"\$dir\" 2>/dev/null || \
        git clone --depth 1 $(printf '%q' "$REPO_URL") \"\$dir\"
    fi"
  SRC="$CLONE_DIR/scripts/mise-init"
  [ -f "$SRC/miserc.toml" ] || die "克隆仓库中未找到 $SRC/miserc.toml"
  ok "已同步远程配置: $SRC"
fi

# ── Dry-run 预览模式（完全不改动 ~/.config/mise 与系统状态） ─────────────────

if [ "$DRY_RUN" = 1 ]; then
  log "🔍 Dry-run 预览 (MISE_CONFIG_DIR=$SRC, Profile=$PROFILE)"
  run_as_user "export PATH=\"\$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/opt/homebrew/Library/Homebrew/vendor/portable-ruby/current/bin:/usr/local/Homebrew/Library/Homebrew/vendor/portable-ruby/current/bin:\$PATH\"
    export npm_config_registry=$(printf '%q' "$npm_config_registry")
    export YARN_NPM_REGISTRY_SERVER=$(printf '%q' "$YARN_NPM_REGISTRY_SERVER")
    export HOMEBREW_API_DOMAIN=$(printf '%q' "$HOMEBREW_API_DOMAIN")
    export HOMEBREW_BOTTLE_DOMAIN=$(printf '%q' "$HOMEBREW_BOTTLE_DOMAIN")
    export HOMEBREW_BREW_GIT_REMOTE=$(printf '%q' "$HOMEBREW_BREW_GIT_REMOTE")
    export HOMEBREW_CORE_GIT_REMOTE=$(printf '%q' "$HOMEBREW_CORE_GIT_REMOTE")
    export HOMEBREW_PIP_INDEX_URL=$(printf '%q' "$HOMEBREW_PIP_INDEX_URL")
    export MISE_CONFIG_DIR=$(printf '%q' "$SRC")
    mise trust --all >/dev/null 2>&1 || true
    mise -C \"\$HOME\" -E $(printf '%q' "$PROFILE") bootstrap --dry-run --force-dotfiles"
  exit 0
fi

# ── 第 4 步：询问可选 Coding Agents（在耗时的 bootstrap 前完成交互） ──────────

AGENT_SCRIPT="$SRC/install-agents.sh"
if [ ! -f "$AGENT_SCRIPT" ]; then
  AGENTS_SPEC=""
elif [ "$AGENTS_SPEC_SET" = 0 ]; then
  if [ -r /dev/tty ] || [ -t 0 ]; then
    log "🤖 选择 Coding Agents"
    AGENTS_SPEC="$(bash "$AGENT_SCRIPT" --prompt)"
  else
    AGENTS_SPEC=""
  fi
else
  AGENTS_SPEC="$(bash "$AGENT_SCRIPT" --prompt --agents "$AGENTS_SPEC")"
fi

# ── 第 5 步：安全备份旧配置并软链 ~/.config/mise -> $SRC ─────────────────────

log "🔗 连接全局配置 ~/.config/mise -> $SRC"
run_as_user "set -euo pipefail
  src=$(printf '%q' "$SRC")
  dest=\"\$HOME/.config/mise\"
  mkdir -p \"\$HOME/.config\" \"\$HOME/.local/bin\"
  if [ -L \"\$dest\" ]; then
    cur=\"\$(cd \"\$dest\" 2>/dev/null && pwd -P || true)\"
    if [ \"\$cur\" != \"\$src\" ]; then
      rm -f \"\$dest\"
      ln -s \"\$src\" \"\$dest\"
    fi
  elif [ -e \"\$dest\" ]; then
    bak=\"\$HOME/.config/mise.bak.\$(date +%Y%m%d-%H%M%S)\"
    mv \"\$dest\" \"\$bak\"
    printf '  ▸ 已备份原有 ~/.config/mise 至 %s\n' \"\$bak\"
    ln -s \"\$src\" \"\$dest\"
  else
    ln -s \"\$src\" \"\$dest\"
  fi

  if [ ! -e \"\$dest/config.toml\" ]; then
    cat > \"\$dest/config.toml\" <<'EOF_LOCAL_CFG'
# 本机单机全局工具（由 mise use -g / mise unuse -g 管理，已被 .gitignore 忽略）
# 公共及分场景配置位于 ~/.config/mise/conf.d/*.toml
EOF_LOCAL_CFG
  fi"
ok "$DISPATCHER_HOME/.config/mise 已指向 $SRC"

# ── 第 6 步：执行 mise bootstrap 并持久化本机场景 (--save-env) ───────────────

log "🚀 执行 mise -E $PROFILE bootstrap --save-env"
run_as_user "export PATH=\"\$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/opt/homebrew/Library/Homebrew/vendor/portable-ruby/current/bin:/usr/local/Homebrew/Library/Homebrew/vendor/portable-ruby/current/bin:\$PATH\"
  export npm_config_registry=$(printf '%q' "$npm_config_registry")
  export YARN_NPM_REGISTRY_SERVER=$(printf '%q' "$YARN_NPM_REGISTRY_SERVER")
  export HOMEBREW_API_DOMAIN=$(printf '%q' "$HOMEBREW_API_DOMAIN")
  export HOMEBREW_BOTTLE_DOMAIN=$(printf '%q' "$HOMEBREW_BOTTLE_DOMAIN")
  export HOMEBREW_BREW_GIT_REMOTE=$(printf '%q' "$HOMEBREW_BREW_GIT_REMOTE")
  export HOMEBREW_CORE_GIT_REMOTE=$(printf '%q' "$HOMEBREW_CORE_GIT_REMOTE")
  export HOMEBREW_PIP_INDEX_URL=$(printf '%q' "$HOMEBREW_PIP_INDEX_URL")
  export MISE_YES=1
  mise trust --all || true
  mise -C \"\$HOME\" -E $(printf '%q' "$PROFILE") bootstrap --yes --update --force-dotfiles --prompt-vars --save-env"
ok "mise bootstrap 完成，本机场景 $PROFILE 已持久化到 miserc.local.toml"

# ── 第 7 步：安装选中的 Coding Agents ────────────────────────────────────────

if [ -n "${AGENTS_SPEC:-}" ] && [ -f "$AGENT_SCRIPT" ]; then
  log "🤖 安装 Coding Agents: $AGENTS_SPEC"
  if [ "$DISPATCHER" = "$(id -un)" ]; then
    bash "$AGENT_SCRIPT" --agents "$AGENTS_SPEC" || warn "部分 coding agents 安装失败"
  else
    sudo -H -u "$DISPATCHER" bash "$AGENT_SCRIPT" --agents "$AGENTS_SPEC" || warn "部分 coding agents 安装失败"
  fi
fi

# ── 第 8 步：Linux Locale 收尾 ───────────────────────────────────────────────

if [ "$OS_KERNEL" = "Linux" ]; then
  log "🌐 配置 Linux Locale (en_US.UTF-8)"
  if [ -f /etc/locale.gen ] && grep -q '^# *en_US.UTF-8 UTF-8' /etc/locale.gen; then
    $SUDO sed -i 's/^# *en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /etc/locale.gen
  fi
  $SUDO locale-gen en_US.UTF-8 >/dev/null 2>&1 || warn "locale-gen en_US.UTF-8 失败"
  $SUDO update-locale LANG=en_US.UTF-8 >/dev/null 2>&1 || true
fi

printf '\n\033[1;32m'
printf '  ╔══════════════════════════════════════════════════════╗\n'
printf '  ║  ✨ 系统初始化完成 (%-30s)  ║\n' "$PROFILE"
printf '  ╚══════════════════════════════════════════════════════╝\n'
printf '\033[0m\n'
printf '  后续日常维护（无需再带 -E 参数）:\n'
printf '    • 预览配置漂移:   \033[1mmise bootstrap status\033[0m / \033[1mmise bootstrap plan\033[0m\n'
printf '    • 同步仓库配置:   \033[1mmise run sync\033[0m\n'
printf '    • 全量升级工具:   \033[1mmise run update\033[0m\n'
printf '    • 本机增删 Agent: \033[1mmise use -g claude codex\033[0m\n'
printf '    • 存放私有密钥:   \033[1m~/.config/shell/secrets.sh\033[0m (0600, 不进 Git)\n\n'
