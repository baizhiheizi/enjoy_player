#!/usr/bin/env bash
# Stage the media_kit Windows libmpv archive where its CMake build expects it,
# with a resuming download and an integrity check.
#
# Why:
#   package:media_kit_libs_windows_video fetches this archive from
#   github.com/media-kit/libmpv-win32-video-build with CMake's file(DOWNLOAD):
#   no retry, no resume, no status check. On this runner's route the transfer
#   is cut off near the end (curl stops short of the 8.37 MiB and the
#   connection closes cleanly), so a truncated body lands on disk, the
#   plugin's MD5 check rejects it, and it raises
#   `Integrity check failed, please try to re-build project again.` naming a 7z
#   path — which reads like a broken checkout rather than a network failure.
#
#   It cannot recover by itself either: the archive path is under build/, and
#   use_short_windows_workdir.ps1 recreates (and excludes build/ from) the
#   staged workspace on every run, so each build starts from zero bytes.
#
# What:
#   Downloads with curl the way tool/prefetch_gradle_distribution.sh does for
#   the Gradle wrapper: pin HTTP/1.1 (the route stalls on HTTP/2 flow control),
#   -C - so a cut transfer resumes from the bytes already on disk instead of
#   restarting, retries with backoff, and verifies the plugin's own MD5 before
#   accepting the file. A partial that makes no forward progress is discarded
#   rather than resumed forever, and every failed attempt reports the bytes and
#   MD5 on disk so the next failure names the transfer, not a 7z path.
#
#   The verified archive is cached under RUNNER_TOOL_CACHE (which survives
#   between jobs on the native runner) and copied into the plugin's
#   CMAKE_BINARY_DIR, build/windows/x64/, so the plugin skips its download.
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
size=8785710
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
  local file="$1" hash
  if command -v md5sum >/dev/null 2>&1; then
    hash="$(md5sum "${file}" 2>/dev/null | awk '{print $1}')"
  elif command -v openssl >/dev/null 2>&1; then
    hash="$(openssl md5 "${file}" 2>/dev/null | awk '{print $NF}')"
  else
    echo "prefetch_mpv_archive: need md5sum or openssl on PATH." >&2
    exit 1
  fi
  # GNU coreutils prefixes the line with a backslash when the path contains
  # one, which every path under a Windows RUNNER_TOOL_CACHE does. Without
  # stripping it the hash never matches and a complete download is discarded.
  printf '%s' "${hash#\\}"
}

verified() {
  [ -f "$1" ] && [ "$(md5_of "$1" || true)" = "${md5}" ]
}

bytes_of() {
  if [ -f "$1" ]; then
    wc -c < "$1" | tr -d ' '
  else
    echo 0
  fi
}

if verified "${cached}"; then
  echo "prefetch_mpv_archive: ${archive} cached and MD5 verified."
else
  echo "prefetch_mpv_archive: fetching ${archive} (${size} bytes) into ${cache_dir}."
  mkdir -p "${cache_dir}"
  partial="${cached}.partial"
  fetched=0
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
      if verified "${partial}"; then
        mv "${partial}" "${cached}"
        echo "prefetch_mpv_archive: downloaded and MD5 verified (attempt ${attempt})."
        fetched=1
        break
      fi
    fi
    after="$(bytes_of "${partial}")"
    echo "prefetch_mpv_archive: attempt ${attempt} left ${after}/${size} bytes" \
      "(md5 $(md5_of "${partial}" || echo none))." >&2
    if [ "${after}" -le "${before}" ]; then
      rm -f "${partial}"
    fi
    sleep $((attempt * 3))
  done
  if [ "${fetched}" -ne 1 ]; then
    echo "prefetch_mpv_archive: could not obtain a verified ${archive}." >&2
    echo "  url: ${url}" >&2
    echo "  expected md5: ${md5} (${size} bytes)" >&2
    exit 1
  fi
fi

mkdir -p "${dest_dir}"
if ! verified "${dest}"; then
  cp "${cached}" "${dest}"
fi
echo "prefetch_mpv_archive: ${dest} (md5 ${md5})"
