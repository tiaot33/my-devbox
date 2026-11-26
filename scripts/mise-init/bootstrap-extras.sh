#!/usr/bin/env bash
# 幂等补充项：
#   - 通用：创建本机私有 shell 占位与密钥文件 (secrets.sh / local.sh / functions.sh)
#   - macOS：官方渠道安装桌面应用（ChatGPT / Magpie / VS Code / Obsidian / Figma）与 Mole CLI
#   - Linux：安装 ble.sh、ComicShannsMono Nerd Font 与 try
set -uo pipefail

log()  { printf '\n\033[1;34m▶ %s\033[0m\n' "$*"; }
warn() { printf '  \033[1;33m⚠  %s\033[0m\n' "$*" >&2; }
step() { printf '  \033[36m▸ %s\033[0m\n' "$*"; }
ok()   { printf '  \033[32m✔ %s\033[0m\n' "$*"; }

download() {
  curl --proto '=https' --tlsv1.2 -fsSL --retry 3 --retry-connrefused "$1" -o "$2" && [ -s "$2" ]
}

mkdir -p \
  "$HOME/.local/bin" \
  "$HOME/.local/src" \
  "$HOME/.config/shell" \
  "$HOME/.config/lazygit" \
  "$HOME/.cache"
(umask 077 && mkdir -p "$HOME/.atuin")

# 清理或提示旧版 ~/.config/atuin/config.toml（Atuin v18.25+ 优先读取 ~/.atuin/config.toml）
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OLD_ATUIN_CFG="$HOME/.config/atuin/config.toml"
SHARED_ATUIN_CFG="$SCRIPT_DIR/dotfiles/common/atuin/config.toml"
if [ -f "$OLD_ATUIN_CFG" ] && [ ! -L "$OLD_ATUIN_CFG" ]; then
  if [ -f "$SHARED_ATUIN_CFG" ] && cmp -s "$OLD_ATUIN_CFG" "$SHARED_ATUIN_CFG"; then
    rm -f "$OLD_ATUIN_CFG"
    rmdir "$HOME/.config/atuin" 2>/dev/null || true
    ok "已清理未改动的旧版 ~/.config/atuin/config.toml"
  else
    warn "检测到自定义过的 $OLD_ATUIN_CFG；Atuin 现优先读取 ~/.atuin/config.toml，请检查并手动迁移自定义项"
  fi
fi

# ── 本机可自由编辑且不进 Git 的 shell 扩展与密钥占位文件 ──────────────────────

if [ ! -e "$HOME/.config/shell/functions.sh" ]; then
  cat > "$HOME/.config/shell/functions.sh" <<'EOF'
# ~/.config/shell/functions.sh
# 用户自定义函数。只在缺失时创建，后续 mise bootstrap 不会覆盖。
EOF
  ok "已创建 ~/.config/shell/functions.sh"
fi

if [ ! -e "$HOME/.config/shell/local.sh" ]; then
  cat > "$HOME/.config/shell/local.sh" <<'EOF'
# ~/.config/shell/local.sh
# 单机私有 alias、环境变量与工作区设置。只在缺失时创建，后续不会覆盖。
EOF
  ok "已创建 ~/.config/shell/local.sh"
fi

if [ ! -e "$HOME/.config/shell/secrets.sh" ]; then
  (
    umask 077
    cat > "$HOME/.config/shell/secrets.sh" <<'EOF'
# ~/.config/shell/secrets.sh (mode 0600)
# 存放 API Keys / Tokens（如 OPENAI_API_KEY、XAI_API_KEY 等），切勿提交进 Git。
EOF
  )
  ok "已创建 ~/.config/shell/secrets.sh (0600)"
else
  chmod 600 "$HOME/.config/shell/secrets.sh" 2>/dev/null || true
fi

# ── macOS 原生安装桌面应用（避免 Homebrew 干扰应用内置自动更新器） ────────────

find_macos_app() {
  local bundle="$1"
  if [ -d "/Applications/$bundle" ]; then
    printf '/Applications/%s\n' "$bundle"
    return 0
  fi
  if [ -d "$HOME/Applications/$bundle" ]; then
    printf '%s/Applications/%s\n' "$HOME" "$bundle"
    return 0
  fi
  return 1
}

macos_app_dest_dir() {
  if [ -w "/Applications" ]; then
    printf '/Applications\n'
  else
    mkdir -p "$HOME/Applications"
    printf '%s/Applications\n' "$HOME"
  fi
}

link_app_cli() {
  local bin_src="$1" bin_name="$2"
  if [ -x "$bin_src" ] && [ ! -e "$HOME/.local/bin/$bin_name" ]; then
    ln -sf "$bin_src" "$HOME/.local/bin/$bin_name"
  fi
}

install_macos_zip_app() {
  local title="$1" bundle="$2" url="$3" tmp_dir dest
  tmp_dir="$(mktemp -d /tmp/mise-init-app.XXXXXX)"
  step "$title: 下载官方安装包 ..."
  if ! download "$url" "$tmp_dir/app.zip"; then
    warn "$title: 下载失败 ($url)"
    rm -rf "$tmp_dir"
    return 1
  fi
  step "$title: 解压并安装到 Applications ..."
  if ditto -x -k "$tmp_dir/app.zip" "$tmp_dir/out" && [ -d "$tmp_dir/out/$bundle" ]; then
    dest="$(macos_app_dest_dir)"
    if ditto "$tmp_dir/out/$bundle" "$dest/$bundle"; then
      xattr -dr com.apple.quarantine "$dest/$bundle" 2>/dev/null || true
      rm -rf "$tmp_dir"
      ok "$title 已安装 ($dest/$bundle)"
      return 0
    fi
  fi
  warn "$title: 解压或写入失败"
  rm -rf "$tmp_dir"
  return 1
}

install_macos_dmg_app() {
  local title="$1" bundle="$2" url="$3" tmp_dir mnt dest rc=1
  tmp_dir="$(mktemp -d /tmp/mise-init-dmg.XXXXXX)"
  mnt="$tmp_dir/mnt"
  mkdir -p "$mnt"
  step "$title: 下载官方 DMG ..."
  if ! download "$url" "$tmp_dir/app.dmg"; then
    warn "$title: 下载失败 ($url)"
    rm -rf "$tmp_dir"
    return 1
  fi
  step "$title: 挂载 DMG 并拷贝到 Applications ..."
  if hdiutil attach -nobrowse -readonly -noverify -mountpoint "$mnt" "$tmp_dir/app.dmg" >/dev/null 2>&1; then
    if [ -d "$mnt/$bundle" ]; then
      dest="$(macos_app_dest_dir)"
      if ditto "$mnt/$bundle" "$dest/$bundle"; then
        xattr -dr com.apple.quarantine "$dest/$bundle" 2>/dev/null || true
        ok "$title 已安装 ($dest/$bundle)"
        rc=0
      fi
    fi
    hdiutil detach "$mnt" -quiet 2>/dev/null || hdiutil detach "$mnt" -force -quiet 2>/dev/null || true
  fi
  [ "$rc" -eq 0 ] || warn "$title: DMG 挂载或拷贝失败"
  rm -rf "$tmp_dir"
  return "$rc"
}

install_macos_native_apps() {
  local arch app_path appcast_url chatgpt_url vscode_url figma_url obs_ver obs_url tmp_sh
  arch="$(uname -m)"

  log "macOS 官方直装应用与工具检查 (Mole / ChatGPT / Magpie / VS Code / Obsidian / Figma)"

  # 0) mole（官方安装脚本 tw93/mole，装入 ~/.local/bin 免 sudo 并支持 mo update 自更新）
  if command -v mole >/dev/null 2>&1 || [ -x "$HOME/.local/bin/mole" ]; then
    ok "mole 已存在 ($(command -v mole 2>/dev/null || printf '%s/.local/bin/mole' "$HOME"))"
  else
    tmp_sh="$(mktemp /tmp/mole-install.XXXXXX)"
    step "mole: 运行官方安装脚本 https://raw.githubusercontent.com/tw93/mole/main/install.sh ..."
    if download "https://raw.githubusercontent.com/tw93/mole/main/install.sh" "$tmp_sh" &&
       bash "$tmp_sh" --prefix "$HOME/.local/bin"; then
      ok "mole 已安装 (~/.local/bin/mole)"
    else
      warn "mole 安装失败"
    fi
    rm -f "$tmp_sh"
  fi

  # 1) ChatGPT.app（OpenAI 官方 Sparkle appcast 最新包）
  if app_path="$(find_macos_app "ChatGPT.app")"; then
    ok "ChatGPT.app 已存在 ($app_path)"
  else
    if [ "$arch" = "arm64" ]; then
      appcast_url="https://persistent.oaistatic.com/codex-app-prod/appcast.xml"
    else
      appcast_url="https://persistent.oaistatic.com/codex-app-prod/appcast-x64.xml"
    fi
    chatgpt_url="$(curl --proto '=https' --tlsv1.2 -fsSL "$appcast_url" 2>/dev/null | grep -oE 'https://persistent\.oaistatic\.com/codex-app-prod/ChatGPT-darwin-[^"]+\.zip' | head -n 1 || true)"
    if [ -n "$chatgpt_url" ]; then
      install_macos_zip_app "ChatGPT.app" "ChatGPT.app" "$chatgpt_url" || true
    else
      warn "ChatGPT.app: 无法从官方 appcast 解析下载链接"
    fi
  fi

  # 2) magpie（官方安装器 usemagpie.ai/install.sh，自带 SHA-256 校验与 CLI 软链）
  if app_path="$(find_macos_app "magpie.app")"; then
    link_app_cli "$app_path/Contents/MacOS/magpie" "magpie"
    ok "magpie.app 已存在 ($app_path)"
  else
    tmp_sh="$(mktemp /tmp/magpie-install.XXXXXX)"
    step "magpie: 运行官方安装脚本 https://usemagpie.ai/install.sh ..."
    if download "https://usemagpie.ai/install.sh" "$tmp_sh" && sh "$tmp_sh"; then
      ok "magpie 已安装"
    else
      warn "magpie 安装失败"
    fi
    rm -f "$tmp_sh"
  fi

  # 3) Visual Studio Code（微软官方稳定版重定向 + code CLI 软链）
  if app_path="$(find_macos_app "Visual Studio Code.app")"; then
    link_app_cli "$app_path/Contents/Resources/app/bin/code" "code"
    ok "Visual Studio Code.app 已存在 ($app_path)"
  else
    if [ "$arch" = "arm64" ]; then
      vscode_url="https://update.code.visualstudio.com/latest/darwin-arm64/stable"
    else
      vscode_url="https://update.code.visualstudio.com/latest/darwin/stable"
    fi
    if install_macos_zip_app "Visual Studio Code" "Visual Studio Code.app" "$vscode_url"; then
      app_path="$(find_macos_app "Visual Studio Code.app" || true)"
      [ -n "$app_path" ] && link_app_cli "$app_path/Contents/Resources/app/bin/code" "code"
    fi
  fi

  # 4) Obsidian（官方 desktop-releases.json 最新 Universal DMG + obsidian CLI 软链）
  if app_path="$(find_macos_app "Obsidian.app")"; then
    link_app_cli "$app_path/Contents/MacOS/obsidian-cli" "obsidian"
    ok "Obsidian.app 已存在 ($app_path)"
  else
    obs_ver="$(curl --proto '=https' --tlsv1.2 -fsSL "https://raw.githubusercontent.com/obsidianmd/obsidian-releases/master/desktop-releases.json" 2>/dev/null | sed -n 's/.*"latestVersion"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1 || true)"
    if [ -n "$obs_ver" ]; then
      obs_url="https://github.com/obsidianmd/obsidian-releases/releases/download/v${obs_ver}/Obsidian-${obs_ver}.dmg"
      if install_macos_dmg_app "Obsidian" "Obsidian.app" "$obs_url"; then
        app_path="$(find_macos_app "Obsidian.app" || true)"
        [ -n "$app_path" ] && link_app_cli "$app_path/Contents/MacOS/obsidian-cli" "obsidian"
      fi
    else
      warn "Obsidian: 无法解析最新版本号"
    fi
  fi

  # 5) Figma（Figma 官方桌面端稳定版）
  if app_path="$(find_macos_app "Figma.app")"; then
    ok "Figma.app 已存在 ($app_path)"
  else
    if [ "$arch" = "arm64" ]; then
      figma_url="https://desktop.figma.com/mac-arm/Figma.zip"
    else
      figma_url="https://desktop.figma.com/mac/Figma.zip"
    fi
    install_macos_zip_app "Figma" "Figma.app" "$figma_url" || true
  fi
}

if [ "$(uname -s)" = "Darwin" ]; then
  install_macos_native_apps
  exit 0
fi

if [ "$(uname -s)" != "Linux" ]; then
  exit 0
fi

# ── Linux 补充组件（ble.sh / Nerd Font / try） ───────────────────────────────

mkdir -p "$HOME/.local/share/fonts" "$HOME/.config/nvim"

log "ble.sh"
if [ -s "$HOME/.local/share/blesh/ble.sh" ]; then
  ok "ble.sh 已安装"
else
  step "clone + make install ..."
  rm -rf "$HOME/.local/src/ble.sh"
  if git clone --recursive --depth 1 --shallow-submodules \
      https://github.com/akinomyoga/ble.sh.git "$HOME/.local/src/ble.sh" &&
     make -C "$HOME/.local/src/ble.sh" install PREFIX="$HOME/.local" &&
     [ -s "$HOME/.local/share/blesh/ble.sh" ]; then
    ok "ble.sh 已安装"
  else
    warn "ble.sh 安装失败"
  fi
fi

log "ComicShannsMono Nerd Font"
font_marker="$HOME/.local/share/fonts/ComicShannsMonoNerdFont-Regular.otf"
if [ -f "$font_marker" ]; then
  ok "字体已存在"
else
  font_zip="$(mktemp /tmp/ComicShannsMono.XXXXXX.zip)"
  if download https://github.com/ryanoasis/nerd-fonts/releases/latest/download/ComicShannsMono.zip "$font_zip" &&
     unzip -o "$font_zip" -d "$HOME/.local/share/fonts" >/dev/null &&
     [ -f "$font_marker" ]; then
    fc-cache -fv "$HOME/.local/share/fonts" >/dev/null 2>&1 || true
    ok "字体已安装"
  else
    warn "字体安装失败"
  fi
  rm -f "$font_zip"
fi

log "try"
try_src="$HOME/.local/src/try"
try_bin="$HOME/.local/bin/try"
if command -v try >/dev/null 2>&1 || [ -x "$try_bin" ]; then
  ok "try 已安装"
elif ! command -v ruby >/dev/null 2>&1; then
  warn "未找到 ruby，跳过 try（需要 APT 包 ruby，MRI ≥ 3.2）"
elif ! ruby -e 'Data.define(:x)' >/dev/null 2>&1; then
  warn "ruby $(ruby -e 'print RUBY_VERSION') 过旧，跳过 try（需要 ≥ 3.2）"
else
  step "clone tobi/try ..."
  rm -rf "$try_src"
  if git clone --depth 1 https://github.com/tobi/try.git "$try_src" &&
     [ -s "$try_src/try.rb" ]; then
    cat > "$try_bin" <<EOF
#!/usr/bin/env bash
exec ruby "$try_src/try.rb" "\$@"
EOF
    chmod +x "$try_bin"
    ok "try 已安装"
  else
    warn "try 安装失败"
    rm -f "$try_bin"
  fi
fi
