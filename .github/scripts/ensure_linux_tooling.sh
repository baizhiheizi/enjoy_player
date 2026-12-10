#!/usr/bin/env bash
# Install Linux build packages only when missing (self-hosted runners).
#
# On the native gh-sr runners the host carries these packages already
# (installed once on the machine), so this is normally a fast no-op. Kept
# as a safety net for any Linux runner where a package is missing.
# Supports Debian/Ubuntu (apt) and Arch/Omarchy (pacman) hosts.
#
# Usage: bash .github/scripts/ensure_linux_tooling.sh [--skip-wpe]
#   --skip-wpe  skip the WPE WebKit prefix + gold linker posture. Only the
#               Linux desktop build compiles the WPE-backed plugin; analyze,
#               flutter test and Android builds never need it, and the
#               deb.debian.org fetch is the step that flakes on this network.
set -euo pipefail

skip_wpe=0
for arg in "$@"; do
  case "$arg" in
    --skip-wpe) skip_wpe=1 ;;
    *) echo "ensure_linux_tooling: unknown option $arg" >&2; exit 2 ;;
  esac
done

packages=(
  clang
  cmake
  curl
  git
  jq
  ninja-build
  pkg-config
  unzip
  xz-utils
  zip
  python3
  libgtk-3-dev
  liblzma-dev
  libsqlite3-dev
  libgstreamer1.0-dev
  libgstreamer-plugins-base1.0-dev
  libsecret-1-dev
  libmpv-dev
  binutils-gold
  libepoxy-dev
  libwayland-dev
  libsoup-3.0-dev
  libjavascriptcoregtk-4.1-dev
  libglvnd-dev
)

ensure_wpe() {
  # WPE WebKit has no Ubuntu packages (noble), so the plugin compiles against a
  # pinned Debian bookworm build extracted into a runner-local prefix. Compile-
  # time only: the shipped artifact resolves WPE from the host (ADR-0092).
  WPE_ROOT="${WPE_ROOT:-$HOME/.cache/wpe-webkit-2.54.3-1}"
  if ! pkg-config --exists wpe-webkit-2.0 2>/dev/null; then
    if [ ! -e "$WPE_ROOT/usr/lib/x86_64-linux-gnu/pkgconfig/wpe-webkit-2.0.pc" ]; then
      echo "WPE WebKit not installed — extracting pinned Debian build into $WPE_ROOT"
      # Extract into a staging dir and rename at the end: the .pc file this
      # branch keys on comes from the first .deb, so extracting in place left
      # a half-populated prefix that every later run mistook for complete.
      staging="$WPE_ROOT.partial"
      rm -rf "$staging" "$WPE_ROOT"
      mkdir -p "$staging"
      for deb in \
        https://deb.debian.org/debian/pool/main/w/wpewebkit/libwpewebkit-2.0-dev_2.54.3-1_amd64.deb \
        https://deb.debian.org/debian/pool/main/w/wpewebkit/libwpewebkit-2.0-1_2.54.3-1_amd64.deb \
        https://deb.debian.org/debian/pool/main/libw/libwpe/libwpe-1.0-1_1.16.3-2_amd64.deb \
        https://deb.debian.org/debian/pool/main/w/wpebackend-fdo/libwpebackend-fdo-1.0-1_1.16.1-1+b1_amd64.deb \
        https://deb.debian.org/debian/pool/main/w/wpebackend-fdo/libwpebackend-fdo-1.0-dev_1.16.1-1+b1_amd64.deb \
        https://deb.debian.org/debian/pool/main/libw/libwpe/libwpe-1.0-dev_1.16.3-2_amd64.deb \
      ; do
        curl -fsSL --retry 5 --retry-all-errors --retry-delay 3 -o "$staging/pkg.deb" "$deb"
        dpkg-deb -x "$staging/pkg.deb" "$staging"
        rm -f "$staging/pkg.deb"
      done
      mv "$staging" "$WPE_ROOT"
    fi
    # Debian pc files bake prefix=/usr and multiarch libdirs; repoint every /usr
    # reference at the extraction root so Cflags/Libs stay inside the prefix.
    find "$WPE_ROOT/usr" -name '*.pc' -print0 2>/dev/null |
      xargs -0 -r sed -i "s|=/usr|=$WPE_ROOT/usr|g"
    export PKG_CONFIG_PATH="$WPE_ROOT/usr/lib/x86_64-linux-gnu/pkgconfig:$WPE_ROOT/usr/lib/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
    if [ -n "${GITHUB_ENV:-}" ]; then
      echo "PKG_CONFIG_PATH=$PKG_CONFIG_PATH" >> "$GITHUB_ENV"
    fi
  fi

  # Compat: the plugin (0.1.0-beta.1) uses WPE_SETTING_DISABLE_ANIMATIONS, which
  # Debian's 2.54 headers predate; the runtime tolerates unregistered keys, so a
  # header-only define is sufficient (animations simply stay enabled).
  settings_h="$WPE_ROOT/usr/include/wpe-webkit-2.0/wpe-platform/wpe/WPESettings.h"
  if [ -e "$settings_h" ] && ! grep -q WPE_SETTING_DISABLE_ANIMATIONS "$settings_h"; then
    printf '\n#ifndef WPE_SETTING_DISABLE_ANIMATIONS\n#define WPE_SETTING_DISABLE_ANIMATIONS "/wpe-platform/disable-animations"\n#endif\n' >> "$settings_h"
  fi

  # Linker posture for the WPE-backed plugin (ADR-0092), set unconditionally on
  # Linux: gold tolerates the versioned shlib references that GNU ld hard-fails
  # on, and the system WPE copy (installed below or via distro packages) may
  # reference icu/jpeg/gst versions newer than the runner's. The shipped
  # artifact resolves everything from the host (ADR-0092).
  if [ -n "${GITHUB_ENV:-}" ]; then
    echo "LDFLAGS=${LDFLAGS:-} -fuse-ld=gold -Wl,--allow-shlib-undefined" >> "$GITHUB_ENV"
  fi
  export LDFLAGS="${LDFLAGS:-} -fuse-ld=gold -Wl,--allow-shlib-undefined"
  # CMake caches linker flags at first configure; the runner's build dir
  # persists between runs, so a stale cache would silently ignore the env.
  rm -f "${GITHUB_WORKSPACE:-$PWD}"/build/linux/x64/*/CMakeCache.txt 2>/dev/null || true
  rm -rf "${GITHUB_WORKSPACE:-$PWD}"/build/linux/x64/*/CMakeFiles 2>/dev/null || true

  # Bare -lwpe-1.0 / -lWPEBackend-fdo-1.0 leak through the pkg-config Requires
  # chain without an -L, so the runtime libraries must sit in the default
  # linker path. Same effect as apt-installing them; the runner is self-hosted.
  # ({ ldconfig || true; } | grep) keeps pipefail from turning a nonzero
  # ldconfig exit (e.g. cache warnings as a non-root user) into a false miss.
  if ! { ldconfig -p 2>/dev/null || true; } | grep -q "libwpe-1.0.so"; then
    if sudo -n true 2>/dev/null; then
      sudo cp -a "${WPE_ROOT:-/nonexistent}/usr/lib/x86_64-linux-gnu/." /usr/lib/x86_64-linux-gnu/
      sudo ldconfig
    elif [ -e "${WPE_ROOT:-/nonexistent}/usr/lib/x86_64-linux-gnu/libwpe-1.0.so" ]; then
      # No passwordless sudo (single-user native host): link against the
      # extracted prefix via LD_LIBRARY_PATH instead of the system path.
      export LD_LIBRARY_PATH="${WPE_ROOT}/usr/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
      if [ -n "${GITHUB_ENV:-}" ]; then
        echo "LD_LIBRARY_PATH=$LD_LIBRARY_PATH" >> "$GITHUB_ENV"
      fi
    fi
  fi
}

if [[ "$skip_wpe" -eq 0 ]]; then
  ensure_wpe
fi

missing=()
if command -v pacman >/dev/null 2>&1 && ! command -v apt-get >/dev/null 2>&1; then
  # Arch/Omarchy host: check Arch package names (Debian -> Arch mapping).
  arch_pkg() {
    case "$1" in
      ninja-build) echo ninja ;;
      pkg-config) echo pkgconf ;;
      xz-utils|liblzma-dev) echo xz ;;
      python3) echo python ;;
      libgtk-3-dev) echo gtk3 ;;
      libsqlite3-dev) echo sqlite ;;
      libgstreamer1.0-dev) echo gstreamer ;;
      libgstreamer-plugins-base1.0-dev) echo gst-plugins-base-libs ;;
      libsecret-1-dev) echo libsecret ;;
      libmpv-dev) echo mpv ;;
      binutils-gold) echo binutils ;;
      libepoxy-dev) echo libepoxy ;;
      libwayland-dev) echo wayland ;;
      libsoup-3.0-dev) echo libsoup3 ;;
      libjavascriptcoregtk-4.1-dev) echo webkit2gtk-4.1 ;;
      libglvnd-dev) echo libglvnd ;;
      *) echo "$1" ;;
    esac
  }
  for pkg in "${packages[@]}"; do
    apkg="$(arch_pkg "$pkg")"
    if ! pacman -Q "$apkg" >/dev/null 2>&1; then
      missing+=("$apkg")
    fi
  done
  if [ "${#missing[@]}" -eq 0 ]; then
    echo "Linux build packages already installed."
    exit 0
  fi
  echo "Installing missing packages: ${missing[*]}"
  sudo pacman -S --needed --noconfirm "${missing[@]}"
  exit 0
fi

for pkg in "${packages[@]}"; do
  if ! dpkg-query -W -f='${Status}' "${pkg}" 2>/dev/null | grep -q 'install ok installed'; then
    missing+=("${pkg}")
  fi
done

if [ "${#missing[@]}" -eq 0 ]; then
  echo "Linux build packages already installed."
  exit 0
fi

echo "Installing missing packages: ${missing[*]}"
sudo apt-get update -y
sudo apt-get install -y "${missing[@]}"
