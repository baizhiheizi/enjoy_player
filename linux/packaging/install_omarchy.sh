#!/usr/bin/env bash
# Install or uninstall a built Enjoy Player Linux bundle for Omarchy / Hyprland.
#
# Usage:
#   bash linux/packaging/install_omarchy.sh [--bundle build/linux/x64/release/bundle] [--prefix ~/.local]
#   bash linux/packaging/install_omarchy.sh --uninstall [--prefix ~/.local]
set -euo pipefail

BUNDLE_DIR="build/linux/x64/release/bundle"
PREFIX="${HOME}/.local"
UNINSTALL=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --bundle)
      BUNDLE_DIR="$2"
      shift 2
      ;;
    --prefix)
      PREFIX="$2"
      shift 2
      ;;
    --uninstall)
      UNINSTALL=1
      shift
      ;;
    -h|--help)
      sed -n '2,6p' "$0"
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      exit 1
      ;;
  esac
done

OPT_DIR="${PREFIX}/opt/enjoy-player"
BIN_LINK="${PREFIX}/bin/enjoy-player"
APPS_DIR="${PREFIX}/share/applications"
ICON_DIR="${PREFIX}/share/icons/hicolor/scalable/apps"
ICON_ROOT="${PREFIX}/share/icons/hicolor"
DESKTOP_FILE="${APPS_DIR}/enjoy-player.desktop"
ICON_FILE="${ICON_DIR}/enjoy_player.svg"

refresh_desktop_caches() {
  if command -v update-desktop-database >/dev/null 2>&1 && [[ -d "$APPS_DIR" ]]; then
    update-desktop-database "$APPS_DIR" >/dev/null 2>&1 || true
  fi
  if command -v gtk-update-icon-cache >/dev/null 2>&1 && [[ -d "$ICON_ROOT" ]]; then
    gtk-update-icon-cache -f -t "$ICON_ROOT" >/dev/null 2>&1 || true
  fi
}

if [[ "$UNINSTALL" -eq 1 ]]; then
  rm -rf "$OPT_DIR"
  rm -f "$BIN_LINK" "$DESKTOP_FILE" "$ICON_FILE"
  refresh_desktop_caches
  echo "Uninstalled Enjoy Player from ${PREFIX}"
  exit 0
fi

if [[ ! -d "$BUNDLE_DIR" || ! -x "$BUNDLE_DIR/enjoy_player" ]]; then
  echo "error: bundle not found at $BUNDLE_DIR (build first with: flutter build linux --release)" >&2
  exit 1
fi

BUNDLE_DIR="$(realpath "$BUNDLE_DIR")"

mkdir -p "$(dirname "$OPT_DIR")" "$(dirname "$BIN_LINK")" "$APPS_DIR" "$ICON_DIR"

rm -rf "$OPT_DIR"
cp -a "$BUNDLE_DIR" "$OPT_DIR"
ln -sf "${OPT_DIR}/enjoy_player" "$BIN_LINK"

LOGO_SRC="${OPT_DIR}/data/flutter_assets/assets/logo-light.svg"
if [[ -f "$LOGO_SRC" ]]; then
  cp "$LOGO_SRC" "$ICON_FILE"
fi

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
Exec=${BIN_LINK} %u
Icon=enjoy_player
Categories=AudioVideo;Player;Education;
MimeType=x-scheme-handler/enjoyplayer;
Terminal=false
StartupNotify=true
StartupWMClass=ai.enjoy.player.enjoy_player
EOF

refresh_desktop_caches

if command -v xdg-mime >/dev/null 2>&1; then
  xdg-mime default enjoy-player.desktop x-scheme-handler/enjoyplayer >/dev/null 2>&1 || true
fi

echo "Installed Enjoy Player to ${OPT_DIR}"
echo "Launcher binary: ${BIN_LINK}"
echo "Desktop entry:   ${DESKTOP_FILE}"
