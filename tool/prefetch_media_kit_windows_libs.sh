#!/usr/bin/env bash
# Stage media_kit's two Windows archives (libmpv and ANGLE) where the plugin's
# CMake build expects them, with a resuming download and an integrity check.
#
# Why:
#   package:media_kit_libs_windows_video fetches both archives from github.com
#   through windows/CMakeLists.txt download_and_verify: CMake file(DOWNLOAD),
#   which retries nothing, resumes nothing and checks no status. One dropped
#   transfer leaves a truncated body, the plugin's own MD5 check rejects it,
#   and it raises `Integrity check failed, please try to re-build project
#   again.` naming a 7z path — which reads like a broken checkout rather than
#   a network failure. The archives are checked in sequence, so the second one
#   only surfaces after the first passes: a bad route costs a full job per
#   archive (libmpv first, then ANGLE.7z).
#
#   Neither can recover by itself: both archives live under build/, and
#   use_short_windows_workdir.ps1 recreates (and excludes build/ from) the
#   staged workspace on every run, so each build starts from zero bytes.
#
# What:
#   Downloads each archive with curl the way
#   tool/prefetch_gradle_distribution.sh does for the Gradle wrapper: pin
#   HTTP/1.1 (the route stalls on HTTP/2 flow control), -C - so a cut transfer
#   resumes from the bytes already on disk instead of restarting, retry with
#   backoff, and verify the plugin's own MD5 before accepting the file. A
#   partial that makes no forward progress is discarded rather than resumed
#   forever, and every failed attempt reports the bytes and MD5 on disk, so the
#   next failure names the transfer instead of a 7z path.
#
#   Each verified archive is cached under RUNNER_TOOL_CACHE (which survives
#   between jobs on the native runner) and copied into the plugin's
#   CMAKE_BINARY_DIR, build/windows/x64/, so the plugin skips its downloads.
#
#   The names, URLs and MD5s mirror media_kit_libs_windows_video's
#   windows/CMakeLists.txt (the pinned 1.0.11). A media_kit bump that changes
#   them must update this script too, or the plugin re-downloads on its own
#   (the build still works, it just loses the protection).
#
# Usage:
#   bash tool/prefetch_media_kit_windows_libs.sh              # build/windows/x64
#   bash tool/prefetch_media_kit_windows_libs.sh <dest-dir>   # stage elsewhere
#   MEDIA_KIT_LIBS_CACHE_DIR=/tmp/mk bash tool/prefetch_media_kit_windows_libs.sh
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# <archive>|<url>|<md5>|<bytes>
archives=(
  "mpv-dev-x86_64-20230924-git-652a1dd.7z|https://github.com/media-kit/libmpv-win32-video-build/releases/download/2023-09-24/mpv-dev-x86_64-20230924-git-652a1dd.7z|a832ef24b3a6ff97cd2560b5b9d04cd8|8785710"
  "ANGLE.7z|https://github.com/alexmercerind/flutter-windows-ANGLE-OpenGL-ES/releases/download/v1.0.1/ANGLE.7z|e866f13e8d552348058afaafe869b1ed|5035414"
)

dest_dir="${1:-${root}/build/windows/x64}"

if [ -n "${MEDIA_KIT_LIBS_CACHE_DIR:-}" ]; then
  cache_dir="${MEDIA_KIT_LIBS_CACHE_DIR}"
elif [ -n "${RUNNER_TOOL_CACHE:-}" ]; then
  cache_dir="${RUNNER_TOOL_CACHE}/media-kit-windows-libs"
else
  cache_dir="${root}/build/.cache/media-kit-windows-libs"
fi

md5_of() {
  local file="$1" hash
  if command -v md5sum >/dev/null 2>&1; then
    hash="$(md5sum "${file}" 2>/dev/null | awk '{print $1}')"
  elif command -v openssl >/dev/null 2>&1; then
    hash="$(openssl md5 "${file}" 2>/dev/null | awk '{print $NF}')"
  else
    echo "prefetch_media_kit_windows_libs: need md5sum or openssl on PATH." >&2
    exit 1
  fi
  # GNU coreutils prefixes the line with a backslash when the path contains
  # one, which every path under a Windows RUNNER_TOOL_CACHE does. Without
  # stripping it the hash never matches and a complete download is discarded.
  printf '%s' "${hash#\\}"
}

verified() {
  [ -f "$1" ] && [ "$(md5_of "$1" || true)" = "$2" ]
}

bytes_of() {
  if [ -f "$1" ]; then
    wc -c < "$1" | tr -d ' '
  else
    echo 0
  fi
}

prefetch_archive() {
  local archive="$1" url="$2" md5="$3" size="$4"
  local cached="${cache_dir}/${archive}"
  local partial="${cached}.partial"
  local attempt before after

  if verified "${cached}" "${md5}"; then
    echo "prefetch_media_kit_windows_libs: ${archive} cached and MD5 verified."
    return 0
  fi

  echo "prefetch_media_kit_windows_libs: fetching ${archive} (${size} bytes)."
  mkdir -p "${cache_dir}"
  for attempt in 1 2 3 4 5; do
    before="$(bytes_of "${partial}")"
    if curl -fsSL --http1.1 \
      --retry 3 \
      --retry-delay 5 \
      --retry-all-errors \
      --connect-timeout 30 \
      --max-time 600 \
      -C - \
      -o "${partial}" \
      "${url}"; then
      if verified "${partial}" "${md5}"; then
        mv "${partial}" "${cached}"
        echo "prefetch_media_kit_windows_libs: ${archive} downloaded and MD5 verified (attempt ${attempt})."
        return 0
      fi
    fi
    after="$(bytes_of "${partial}")"
    echo "prefetch_media_kit_windows_libs: ${archive} attempt ${attempt} left" \
      "${after}/${size} bytes (md5 $(md5_of "${partial}" || echo none))." >&2
    if [ "${after}" -le "${before}" ]; then
      rm -f "${partial}"
    fi
    sleep $((attempt * 3))
  done

  echo "prefetch_media_kit_windows_libs: could not obtain a verified ${archive}." >&2
  echo "  url: ${url}" >&2
  echo "  expected md5: ${md5} (${size} bytes)" >&2
  return 1
}

mkdir -p "${dest_dir}"
for spec in "${archives[@]}"; do
  IFS='|' read -r archive url md5 size <<<"${spec}"
  prefetch_archive "${archive}" "${url}" "${md5}" "${size}"
  dest="${dest_dir}/${archive}"
  if ! verified "${dest}" "${md5}"; then
    cp "${cache_dir}/${archive}" "${dest}"
  fi
  echo "prefetch_media_kit_windows_libs: ${dest} (md5 ${md5})"
done
