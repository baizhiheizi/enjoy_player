#!/bin/sh
# Install or uninstall Enjoy Player on macOS and Linux.
#
# Usage:
#   curl -fsSL https://player.enjoy.bot/install.sh | sh
#   curl -fsSL https://player.enjoy.bot/install.sh | sh -s -- --version 0.12.0
#   curl -fsSL https://player.enjoy.bot/install.sh | sh -s -- --uninstall
#
# Options:
#   --version <ver>       Install a specific version (default: latest from manifest)
#   --dir <path>          macOS install directory (default: /Applications, falls back to ~/Applications)
#   --prefix <path>       Linux install prefix (default: ~/.local)
#   --dl-base <url>       Release CDN base URL (default: https://dl.enjoy.bot/player)
#   --manifest-url <url>  Manifest JSON URL (default: <dl-base>/latest.json)
#   --sha256 <hex>        Expected SHA-256 checksum override (useful with --version)
#   --uninstall           Remove Enjoy Player from this machine
#   -h, --help            Show this help message and exit

set -eu

main() {
  DEFAULT_DL_BASE="https://dl.enjoy.bot/player"

  VERSION="${ENJOY_PLAYER_VERSION:-}"
  INSTALL_DIR="${ENJOY_PLAYER_INSTALL_DIR:-}"
  DIR_EXPLICIT=0
  if [ -n "$INSTALL_DIR" ]; then
    DIR_EXPLICIT=1
  fi
  PREFIX="${ENJOY_PLAYER_PREFIX:-${HOME}/.local}"
  PREFIX_EXPLICIT=0
  if [ -n "${ENJOY_PLAYER_PREFIX:-}" ]; then
    PREFIX_EXPLICIT=1
  fi
  DL_BASE="${ENJOY_PLAYER_DL_BASE:-$DEFAULT_DL_BASE}"
  MANIFEST_URL="${ENJOY_PLAYER_MANIFEST_URL:-}"
  SHA256_OVERRIDE="${ENJOY_PLAYER_SHA256:-}"
  UNINSTALL=0

  while [ $# -gt 0 ]; do
    case "$1" in
      --version)
        [ $# -ge 2 ] || die "Missing value for --version"
        VERSION="$2"
        shift 2
        ;;
      --version=*)
        VERSION="${1#--version=}"
        shift
        ;;
      --dir)
        [ $# -ge 2 ] || die "Missing value for --dir"
        INSTALL_DIR="$2"
        DIR_EXPLICIT=1
        shift 2
        ;;
      --dir=*)
        INSTALL_DIR="${1#--dir=}"
        DIR_EXPLICIT=1
        shift
        ;;
      --prefix)
        [ $# -ge 2 ] || die "Missing value for --prefix"
        PREFIX="$2"
        PREFIX_EXPLICIT=1
        shift 2
        ;;
      --prefix=*)
        PREFIX="${1#--prefix=}"
        PREFIX_EXPLICIT=1
        shift
        ;;
      --dl-base)
        [ $# -ge 2 ] || die "Missing value for --dl-base"
        DL_BASE="$2"
        shift 2
        ;;
      --dl-base=*)
        DL_BASE="${1#--dl-base=}"
        shift
        ;;
      --manifest-url)
        [ $# -ge 2 ] || die "Missing value for --manifest-url"
        MANIFEST_URL="$2"
        shift 2
        ;;
      --manifest-url=*)
        MANIFEST_URL="${1#--manifest-url=}"
        shift
        ;;
      --sha256)
        [ $# -ge 2 ] || die "Missing value for --sha256"
        SHA256_OVERRIDE="$2"
        shift 2
        ;;
      --sha256=*)
        SHA256_OVERRIDE="${1#--sha256=}"
        shift
        ;;
      --uninstall)
        UNINSTALL=1
        shift
        ;;
      -h|--help)
        print_usage
        exit 0
        ;;
      *)
        die "Unknown option: $1 (run with --help for usage)"
        ;;
    esac
  done

  DL_BASE="${DL_BASE%/}"
  if [ -z "$MANIFEST_URL" ]; then
    MANIFEST_URL="${DL_BASE}/latest.json"
  fi

  if [ -n "$VERSION" ]; then
    VERSION="${VERSION#v}"
    if ! printf '%s\n' "$VERSION" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+([+-][0-9A-Za-z._-]+)?$'; then
      die "Invalid version format: $VERSION"
    fi
  fi

  if [ -n "$SHA256_OVERRIDE" ]; then
    SHA256_OVERRIDE="$(to_lower "$SHA256_OVERRIDE")"
    if ! printf '%s\n' "$SHA256_OVERRIDE" | grep -Eq '^[0-9a-f]{64}$'; then
      die "Invalid SHA-256 hex digest: $SHA256_OVERRIDE"
    fi
  fi

  OS_NAME="${ENJOY_PLAYER_OS:-$(uname -s)}"
  ARCH_NAME="${ENJOY_PLAYER_ARCH:-$(uname -m)}"

  case "$OS_NAME" in
    Darwin)
      if [ "$UNINSTALL" -eq 1 ]; then
        uninstall_macos
      else
        install_macos
      fi
      ;;
    Linux)
      if [ "$UNINSTALL" -eq 1 ]; then
        uninstall_linux
      else
        install_linux
      fi
      ;;
    MINGW*|MSYS*|CYGWIN*)
      die "Windows detected. Run in PowerShell instead: irm https://player.enjoy.bot/install.ps1 | iex"
      ;;
    *)
      die "Unsupported operating system: $OS_NAME"
      ;;
  esac
}

print_usage() {
  cat <<'EOF'
Enjoy Player installer for macOS and Linux

Usage:
  curl -fsSL https://player.enjoy.bot/install.sh | sh
  curl -fsSL https://player.enjoy.bot/install.sh | sh -s -- [options]

Options:
  --version <ver>       Install a specific version (default: latest from manifest)
  --dir <path>          macOS install directory (default: /Applications, falls back to ~/Applications)
  --prefix <path>       Linux install prefix (default: ~/.local)
  --dl-base <url>       Release CDN base URL (default: https://dl.enjoy.bot/player)
  --manifest-url <url>  Manifest JSON URL (default: <dl-base>/latest.json)
  --sha256 <hex>        Expected SHA-256 checksum override (useful with --version)
  --uninstall           Remove Enjoy Player from this machine
  -h, --help            Show this help message and exit

Environment variables:
  ENJOY_PLAYER_VERSION
  ENJOY_PLAYER_INSTALL_DIR
  ENJOY_PLAYER_PREFIX
  ENJOY_PLAYER_DL_BASE
  ENJOY_PLAYER_MANIFEST_URL
  ENJOY_PLAYER_SHA256
EOF
}

say() {
  printf '%s\n' "$*"
}

warn() {
  printf 'warning: %s\n' "$*" >&2
}

die() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

to_lower() {
  printf '%s' "$1" | tr '[:upper:]' '[:lower:]'
}

make_temp_dir() {
  mktemp -d "${TMPDIR:-/tmp}/enjoy-player-install.XXXXXX"
}

download_file() {
  src_url="$1"
  dest_path="$2"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL --retry 3 --retry-delay 2 -o "$dest_path" "$src_url"
  elif command -v wget >/dev/null 2>&1; then
    wget -q -O "$dest_path" "$src_url"
  else
    die "Neither curl nor wget was found on PATH."
  fi
}

compute_sha256() {
  target="$1"
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$target" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$target" | awk '{print $1}'
  elif command -v openssl >/dev/null 2>&1; then
    openssl dgst -sha256 "$target" | awk '{print $NF}'
  else
    die "No SHA-256 tool found (need sha256sum, shasum, or openssl)."
  fi
}

verify_sha256() {
  file_path="$1"
  expected="$(to_lower "$2")"
  actual="$(to_lower "$(compute_sha256 "$file_path")")"
  if [ "$actual" != "$expected" ]; then
    die "SHA-256 verification failed for $(basename "$file_path"): expected $expected, got $actual"
  fi
}

# Print "version<TAB>url<TAB>sha256" for the requested asset key ("macos" or "linux").
parse_manifest() {
  manifest_file="$1"
  asset_key="$2"

  if command -v jq >/dev/null 2>&1; then
    jq -r --arg k "$asset_key" \
      '[(.version // ""), (.assets[$k].url // ""), (.assets[$k].sha256 // "")] | @tsv' \
      "$manifest_file"
    return 0
  fi

  # Pure POSIX awk fallback (avoids calling /usr/bin/python3 on macOS, which can
  # trigger an Xcode Command Line Tools install prompt on a clean Mac).
  awk -v key="$asset_key" '
    {
      gsub(/\r/, "")
      doc = doc " " $0
    }
    END {
      n = length(doc)
      depth = 0
      in_str = 0
      esc = 0
      in_assets = 0
      assets_depth = -1
      in_target = 0
      target_depth = -1
      expect_colon = 0
      last_key = ""
      last_key_depth = -1
      ver = ""
      url = ""
      sha = ""

      for (i = 1; i <= n; i++) {
        ch = substr(doc, i, 1)

        if (in_str) {
          if (esc) {
            cur_str = cur_str ch
            esc = 0
          } else if (ch == "\\") {
            cur_str = cur_str ch
            esc = 1
          } else if (ch == "\"") {
            in_str = 0
            # Look ahead past whitespace to see if this string is a key or a value.
            j = i + 1
            while (j <= n && substr(doc, j, 1) ~ /[ \t\n]/) {
              j++
            }
            next_ch = (j <= n) ? substr(doc, j, 1) : ""
            if (next_ch == ":") {
              last_key = cur_str
              last_key_depth = depth
              expect_colon = 1
            } else if (last_key != "" && last_key_depth == depth) {
              if (depth == 1 && last_key == "version" && ver == "") {
                ver = cur_str
              } else if (in_target && depth == target_depth) {
                if (last_key == "url" && url == "") {
                  url = cur_str
                } else if (last_key == "sha256" && sha == "") {
                  sha = cur_str
                }
              }
              last_key = ""
            }
          } else {
            cur_str = cur_str ch
          }
          continue
        }

        if (ch == "\"") {
          in_str = 1
          cur_str = ""
        } else if (ch == ":") {
          expect_colon = 0
        } else if (ch == "{") {
          depth++
          if (expect_colon == 0 && last_key != "") {
            if (depth == 2 && last_key == "assets") {
              in_assets = 1
              assets_depth = depth
            } else if (in_assets && depth == assets_depth + 1 && last_key == key) {
              in_target = 1
              target_depth = depth
            }
            last_key = ""
          }
        } else if (ch == "}") {
          if (in_target && depth == target_depth) {
            in_target = 0
            target_depth = -1
          }
          if (in_assets && depth == assets_depth) {
            in_assets = 0
            assets_depth = -1
          }
          depth--
        } else if (ch !~ /[ \t\n]/) {
          if (expect_colon == 0) {
            last_key = ""
          }
        }
      }

      printf "%s\t%s\t%s\n", ver, url, sha
    }
  ' "$manifest_file"
}

resolve_release_asset() {
  platform_key="$1"
  work_dir="$2"
  manifest_path="${work_dir}/latest.json"

  manifest_ver=""
  asset_url=""
  asset_sha=""

  if [ -z "$VERSION" ]; then
    say "==> Fetching release manifest from ${MANIFEST_URL}"
    download_file "$MANIFEST_URL" "$manifest_path"
    parsed="$(parse_manifest "$manifest_path" "$platform_key")"
    IFS='	' read -r manifest_ver asset_url asset_sha <<EOF
$parsed
EOF
    [ -n "$manifest_ver" ] || die "Could not read version from manifest: ${MANIFEST_URL}"
    [ -n "$asset_url" ] || die "Manifest does not contain an asset for ${platform_key}."
    RESOLVED_VERSION="$manifest_ver"
    RESOLVED_URL="$asset_url"
    RESOLVED_SHA="${SHA256_OVERRIDE:-$asset_sha}"
    return 0
  fi

  RESOLVED_VERSION="$VERSION"
  if [ -z "$SHA256_OVERRIDE" ]; then
    if download_file "$MANIFEST_URL" "$manifest_path" 2>/dev/null; then
      parsed="$(parse_manifest "$manifest_path" "$platform_key")"
      IFS='	' read -r manifest_ver asset_url asset_sha <<EOF
$parsed
EOF
      if [ "$manifest_ver" = "$VERSION" ] && [ -n "$asset_url" ]; then
        RESOLVED_URL="$asset_url"
        RESOLVED_SHA="$asset_sha"
        return 0
      fi
    fi
  fi

  case "$platform_key" in
    macos)
      RESOLVED_URL="${DL_BASE}/${VERSION}/EnjoyPlayer-macOS-v${VERSION}.zip"
      ;;
    linux)
      RESOLVED_URL="${DL_BASE}/${VERSION}/enjoy-player-${VERSION}-x86_64.AppImage"
      ;;
    *)
      die "Unknown platform key: $platform_key"
      ;;
  esac
  RESOLVED_SHA="$SHA256_OVERRIDE"
}

copy_macos_bundle() {
  src_bundle="$1"
  dest_bundle="$2"
  if command -v ditto >/dev/null 2>&1; then
    ditto "$src_bundle" "$dest_bundle"
  else
    cp -Rp "$src_bundle" "$dest_bundle"
  fi
}

install_macos() {
  if command -v sw_vers >/dev/null 2>&1; then
    mac_ver="$(sw_vers -productVersion 2>/dev/null || true)"
    mac_major="${mac_ver%%.*}"
    if [ -n "$mac_major" ] && [ "$mac_major" -lt 12 ] 2>/dev/null; then
      warn "Enjoy Player requires macOS 12 or later (detected ${mac_ver})."
    fi
  fi

  if [ "$DIR_EXPLICIT" -eq 0 ]; then
    INSTALL_DIR="/Applications"
    if [ ! -w "$INSTALL_DIR" ] || { [ -e "${INSTALL_DIR}/Enjoy Player.app" ] && [ ! -w "${INSTALL_DIR}/Enjoy Player.app" ]; }; then
      INSTALL_DIR="${HOME}/Applications"
      say "==> /Applications is not writable; installing into ${INSTALL_DIR}"
    fi
  fi

  WORK_DIR="$(make_temp_dir)"
  MOUNT_DIR=""
  trap '
    if [ -n "${MOUNT_DIR:-}" ] && command -v hdiutil >/dev/null 2>&1; then
      hdiutil detach "$MOUNT_DIR" -quiet >/dev/null 2>&1 || true
    fi
    rm -rf "${WORK_DIR:-}"
  ' EXIT

  resolve_release_asset macos "$WORK_DIR"

  archive_name="$(basename "${RESOLVED_URL%%\?*}")"
  archive_path="${WORK_DIR}/${archive_name}"
  say "==> Downloading Enjoy Player ${RESOLVED_VERSION} for macOS"
  download_file "$RESOLVED_URL" "$archive_path"

  if [ -n "$RESOLVED_SHA" ]; then
    say "==> Verifying SHA-256 checksum"
    verify_sha256 "$archive_path" "$RESOLVED_SHA"
  else
    warn "No SHA-256 checksum available for pinned version ${RESOLVED_VERSION}; skipping verification."
  fi

  extract_dir="${WORK_DIR}/extract"
  mkdir -p "$extract_dir"

  case "$archive_name" in
    *.zip)
      say "==> Extracting ${archive_name}"
      if command -v ditto >/dev/null 2>&1; then
        ditto -x -k "$archive_path" "$extract_dir"
      elif command -v unzip >/dev/null 2>&1; then
        unzip -q "$archive_path" -d "$extract_dir"
      else
        die "Neither ditto nor unzip was found to extract ${archive_name}."
      fi
      ;;
    *.dmg)
      command -v hdiutil >/dev/null 2>&1 || die "hdiutil is required to install from ${archive_name}."
      MOUNT_DIR="${WORK_DIR}/mount"
      mkdir -p "$MOUNT_DIR"
      say "==> Mounting ${archive_name}"
      hdiutil attach "$archive_path" -nobrowse -readonly -mountpoint "$MOUNT_DIR" -quiet
      copy_macos_bundle "$MOUNT_DIR" "$extract_dir"
      hdiutil detach "$MOUNT_DIR" -quiet || true
      MOUNT_DIR=""
      ;;
    *)
      die "Unsupported macOS archive format: ${archive_name}"
      ;;
  esac

  app_src=""
  if [ -d "${extract_dir}/Enjoy Player.app" ]; then
    app_src="${extract_dir}/Enjoy Player.app"
  else
    for candidate in "${extract_dir}"/*.app; do
      if [ -d "$candidate" ]; then
        app_src="$candidate"
        break
      fi
    done
  fi
  [ -n "$app_src" ] || die "Could not find an .app bundle inside ${archive_name}."

  if command -v pgrep >/dev/null 2>&1 && pgrep -x "Enjoy Player" >/dev/null 2>&1; then
    if command -v osascript >/dev/null 2>&1; then
      say "==> Closing running Enjoy Player instance"
      osascript -e 'tell application "Enjoy Player" to quit' >/dev/null 2>&1 || true
      tries=0
      while pgrep -x "Enjoy Player" >/dev/null 2>&1 && [ "$tries" -lt 10 ]; do
        sleep 0.5
        tries=$((tries + 1))
      done
    fi
  fi

  mkdir -p "$INSTALL_DIR"
  target_app="${INSTALL_DIR}/Enjoy Player.app"
  staging_app="${INSTALL_DIR}/.Enjoy Player.app.staging.$$"
  backup_app="${INSTALL_DIR}/.Enjoy Player.app.bak.$$"

  rm -rf "$staging_app" "$backup_app"
  copy_macos_bundle "$app_src" "$staging_app"

  if [ -e "$target_app" ]; then
    mv "$target_app" "$backup_app"
  fi

  if ! mv "$staging_app" "$target_app"; then
    rm -rf "$staging_app"
    if [ -e "$backup_app" ]; then
      mv "$backup_app" "$target_app" || true
    fi
    die "Failed to move Enjoy Player.app into ${INSTALL_DIR}."
  fi
  rm -rf "$backup_app"

  say ""
  say "Installed Enjoy Player ${RESOLVED_VERSION} to ${target_app}"
  say "Launch with: open -a \"${target_app}\""
}

uninstall_macos() {
  removed=0
  if [ "$DIR_EXPLICIT" -eq 1 ]; then
    candidates="$INSTALL_DIR"
  else
    candidates="/Applications
${HOME}/Applications"
  fi

  old_ifs="$IFS"
  IFS='
'
  for dir in $candidates; do
    app_path="${dir}/Enjoy Player.app"
    if [ -e "$app_path" ]; then
      rm -rf "$app_path"
      say "Removed ${app_path}"
      removed=1
    fi
  done
  IFS="$old_ifs"

  if [ "$removed" -eq 0 ]; then
    say "Enjoy Player is not installed."
  fi
}

linux_data_dir() {
  if [ "$PREFIX_EXPLICIT" -eq 0 ]; then
    printf '%s\n' "${XDG_DATA_HOME:-${HOME}/.local/share}"
  else
    printf '%s\n' "${PREFIX}/share"
  fi
}

linux_exec_line() {
  bin_path="$1"
  if printf '%s\n' "$bin_path" | grep -Eq '[[:space:]"'\''\\$`;&|<>*?#()]'; then
    escaped="$(printf '%s' "$bin_path" | sed 's/\\/\\\\/g; s/"/\\"/g; s/\$/\\$/g; s/`/\\`/g')"
    printf '"%s" %%u\n' "$escaped"
  else
    printf '%s %%u\n' "$bin_path"
  fi
}

refresh_linux_caches() {
  apps_dir="$1"
  icon_root="$2"
  if command -v update-desktop-database >/dev/null 2>&1 && [ -d "$apps_dir" ]; then
    update-desktop-database "$apps_dir" >/dev/null 2>&1 || true
  fi
  if command -v gtk-update-icon-cache >/dev/null 2>&1 && [ -d "$icon_root" ]; then
    gtk-update-icon-cache -f -t "$icon_root" >/dev/null 2>&1 || true
  fi
}

install_linux() {
  case "$ARCH_NAME" in
    x86_64|amd64) ;;
    *)
      die "Linux builds currently support x86_64 only (detected ${ARCH_NAME})."
      ;;
  esac

  WORK_DIR="$(make_temp_dir)"
  trap 'rm -rf "${WORK_DIR:-}"' EXIT

  resolve_release_asset linux "$WORK_DIR"

  appimage_tmp="${WORK_DIR}/enjoy-player.AppImage"
  say "==> Downloading Enjoy Player ${RESOLVED_VERSION} for Linux (x86_64)"
  download_file "$RESOLVED_URL" "$appimage_tmp"

  if [ -n "$RESOLVED_SHA" ]; then
    say "==> Verifying SHA-256 checksum"
    verify_sha256 "$appimage_tmp" "$RESOLVED_SHA"
  else
    warn "No SHA-256 checksum available for pinned version ${RESOLVED_VERSION}; skipping verification."
  fi

  chmod 755 "$appimage_tmp"

  OPT_DIR="${PREFIX}/opt/enjoy-player"
  APPIMAGE_DEST="${OPT_DIR}/enjoy-player.AppImage"
  BIN_DIR="${PREFIX}/bin"
  BIN_PATH="${BIN_DIR}/enjoy-player"
  DATA_DIR="$(linux_data_dir)"
  APPS_DIR="${DATA_DIR}/applications"
  DESKTOP_FILE="${APPS_DIR}/enjoy-player.desktop"
  ICON_ROOT="${DATA_DIR}/icons/hicolor"
  ICON_DIR="${ICON_ROOT}/scalable/apps"
  ICON_FILE="${ICON_DIR}/enjoy_player.svg"

  mkdir -p "$OPT_DIR" "$BIN_DIR" "$APPS_DIR" "$ICON_DIR"

  # Best-effort icon extraction from the AppImage before moving it into place.
  icon_extract_dir="${WORK_DIR}/icon-extract"
  mkdir -p "$icon_extract_dir"
  if (cd "$icon_extract_dir" && APPIMAGE_EXTRACT_AND_RUN=1 "$appimage_tmp" --appimage-extract enjoy_player.svg >/dev/null 2>&1); then
    if [ -f "${icon_extract_dir}/squashfs-root/enjoy_player.svg" ]; then
      cp "${icon_extract_dir}/squashfs-root/enjoy_player.svg" "$ICON_FILE"
    fi
  fi

  staged_appimage="${OPT_DIR}/.enjoy-player.AppImage.staging.$$"
  cp "$appimage_tmp" "$staged_appimage"
  chmod 755 "$staged_appimage"
  mv -f "$staged_appimage" "$APPIMAGE_DEST"

  cat > "$BIN_PATH" <<EOF
#!/bin/sh
set -eu
APPIMAGE_PATH="${APPIMAGE_DEST}"
if [ -z "\${APPIMAGE_EXTRACT_AND_RUN:-}" ]; then
  has_fuse=0
  if [ -e /dev/fuse ]; then
    ldconfig_bin=""
    if command -v ldconfig >/dev/null 2>&1; then
      ldconfig_bin="ldconfig"
    elif [ -x /sbin/ldconfig ]; then
      ldconfig_bin="/sbin/ldconfig"
    elif [ -x /usr/sbin/ldconfig ]; then
      ldconfig_bin="/usr/sbin/ldconfig"
    fi
    if [ -n "\$ldconfig_bin" ] && "\$ldconfig_bin" -p 2>/dev/null | grep -q 'libfuse\.so\.2'; then
      has_fuse=1
    fi
  fi
  if [ "\$has_fuse" -eq 0 ]; then
    export APPIMAGE_EXTRACT_AND_RUN=1
  fi
fi
exec "\$APPIMAGE_PATH" "\$@"
EOF
  chmod 755 "$BIN_PATH"

  exec_line="$(linux_exec_line "$BIN_PATH")"
  cat > "$DESKTOP_FILE" <<EOF
[Desktop Entry]
Type=Application
Name=Enjoy Player
GenericName=Language Learning Player
Comment=Cross-platform language-learning player
Comment[zh_CN]=跨平台语言学习播放器
Comment[ja]=クロスプラットフォーム言語学習プレーヤー
Comment[ko]=크로스 플랫폼 언어 학습 플레이어
Comment[ar]=مشغل تعلم اللغات متعدد المنصات
Exec=${exec_line}
Icon=enjoy_player
Categories=AudioVideo;Player;Education;
MimeType=x-scheme-handler/enjoyplayer;
Terminal=false
StartupNotify=true
StartupWMClass=ai.enjoy.player.enjoy_player
EOF

  refresh_linux_caches "$APPS_DIR" "$ICON_ROOT"
  if command -v xdg-mime >/dev/null 2>&1; then
    xdg-mime default enjoy-player.desktop x-scheme-handler/enjoyplayer >/dev/null 2>&1 || true
  fi

  say ""
  say "Installed Enjoy Player ${RESOLVED_VERSION}"
  say "  AppImage:      ${APPIMAGE_DEST}"
  say "  Launcher:      ${BIN_PATH}"
  say "  Desktop entry: ${DESKTOP_FILE}"

  case ":${PATH}:" in
    *":${BIN_DIR}:"*) ;;
    *)
      say ""
      say "Note: ${BIN_DIR} is not on your PATH. Add it to your shell profile or run:"
      say "  ${BIN_PATH}"
      ;;
  esac

  if ! command -v ffmpeg >/dev/null 2>&1; then
    say ""
    say "Optional: install ffmpeg on your PATH for Echo pitch contours and audio extraction."
  fi
}

uninstall_linux() {
  OPT_DIR="${PREFIX}/opt/enjoy-player"
  BIN_PATH="${PREFIX}/bin/enjoy-player"
  DATA_DIR="$(linux_data_dir)"
  APPS_DIR="${DATA_DIR}/applications"
  DESKTOP_FILE="${APPS_DIR}/enjoy-player.desktop"
  SCHEME_FILE="${APPS_DIR}/enjoy-player-scheme.desktop"
  ICON_ROOT="${DATA_DIR}/icons/hicolor"
  ICON_FILE="${ICON_ROOT}/scalable/apps/enjoy_player.svg"

  rm -rf "$OPT_DIR"
  rm -f "$BIN_PATH" "$DESKTOP_FILE" "$SCHEME_FILE" "$ICON_FILE"
  refresh_linux_caches "$APPS_DIR" "$ICON_ROOT"
  say "Uninstalled Enjoy Player from ${PREFIX}"
}

main "$@"
