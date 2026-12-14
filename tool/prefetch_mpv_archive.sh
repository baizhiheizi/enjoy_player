#!/usr/bin/env bash
# Stage the media_kit Windows libmpv archive where its CMake build expects it,
# with retries and an integrity check.
#
# Why:
#   package:media_kit_libs_windows_video fetches this archive from
#   github.com/media-kit/libmpv-win32-video-build with CMake's file(DOWNLOAD):
#   no retry, no resume, no status check. On this pool the route drops
#   transfers (the same route behind ADR-0101 and ADR-0107), so a truncated or
#   proxied body lands on disk, the plugin's MD5 check notices, and it raises
#   `Integrity check failed, please try to re-build project again.` pointing
#   at a 7z path — which reads like a broken checkout rather than a network
#   failure, and costs a full job to discover.
#
#   It cannot recover by itself either: the archive path is under build/, and
#   use_short_windows_workdir.ps1 recreates (and excludes build/ from) the
#   staged workspace on every run, so each build starts from zero bytes.
#
# What:
#   Fetches the pinned archive with curl (retries with backoff), verifies the
#   plugin's own MD5, caches the verified file under RUNNER_TOOL_CACHE (which
#   survives between jobs on the native runner) and copies it into the
#   plugin's CMAKE_BINARY_DIR, build/windows/x64/. A verified file is reused
#   without a network round-trip, and the plugin then skips its download.
#
#   The name, URL and MD5 mirror media_kit_libs_windows_video's
#   windows/CMakeLists.txt (the pinned 1.0.11). A media_kit bump that changes
#   them must update this script too, or the plugin re-downloads on its own
#   (the build still works, it just loses the protection).
#
# Usage:
#   bash tool/prefetch_mpv_archive.sh              # stage into build/windows/x64
#   bash tool/prefetch_mpv_archive.sh <dest-dir>   # stage elsewhere
#   MPV_LIBMPV_CACHE_DIR=/tmp/mpv bash tool/prefetch_mpv_archive.sh
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

archive="mpv-dev-x86_64-20230924-git-652a1dd.7z"
md5="a832ef24b3a6ff97cd2560b5b9d04cd8"
url="https://github.com/media-kit/libmpv-win32-video-build/releases/download/2023-09-24/${archive}"

dest_dir="${1:-${root}/build/windows/x64}"
dest="${dest_dir}/${archive}"

if [ -n "${MPV_LIBMPV_CACHE_DIR:-}" ]; then
  cache_dir="${MPV_LIBMPV_CACHE_DIR}"
elif [ -n "${RUNNER_TOOL_CACHE:-}" ]; then
  cache_dir="${RUNNER_TOOL_CACHE}/media-kit-libmpv"
else
  cache_dir="${root}/build/.cache/media-kit-libmpv"
fi
cached="${cache_dir}/${archive}"

md5_of() {
  local file="$1"
  if command -v md5sum >/dev/null 2>&1; then
    md5sum "${file}" 2>/dev/null | awk '{print $1}'
  elif command -v openssl >/dev/null 2>&1; then
    openssl md5 "${file}" 2>/dev/null | awk '{print $NF}'
  else
    echo "prefetch_mpv_archive: need md5sum or openssl on PATH." >&2
    exit 1
  fi
}

verified() {
  [ -f "$1" ] && [ "$(md5_of "$1" || true)" = "${md5}" ]
}

if verified "${cached}"; then
  echo "prefetch_mpv_archive: ${archive} cached and MD5 verified."
else
  mkdir -p "${cache_dir}"
  partial="${cached}.partial"
  fetched=0
  for attempt in 1 2 3; do
    rm -f "${partial}"
    if curl -fL \
      --retry 3 \
      --retry-delay 2 \
      --retry-all-errors \
      --connect-timeout 30 \
      --max-time 300 \
      -o "${partial}" \
      "${url}"; then
      if verified "${partial}"; then
        mv "${partial}" "${cached}"
        echo "prefetch_mpv_archive: downloaded and MD5 verified (attempt ${attempt})."
        fetched=1
        break
      fi
      echo "prefetch_mpv_archive: MD5 mismatch (attempt ${attempt})." >&2
    else
      echo "prefetch_mpv_archive: download failed (attempt ${attempt})." >&2
    fi
    rm -f "${partial}"
    sleep 2
  done
  if [ "${fetched}" -ne 1 ]; then
    echo "prefetch_mpv_archive: could not obtain a verified ${archive}." >&2
    echo "  url: ${url}" >&2
    echo "  expected md5: ${md5}" >&2
    exit 1
  fi
fi

mkdir -p "${dest_dir}"
if ! verified "${dest}"; then
  cp "${cached}" "${dest}"
fi
echo "prefetch_mpv_archive: ${dest} (md5 ${md5})"
