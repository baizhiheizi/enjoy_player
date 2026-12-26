#!/usr/bin/env bash
# Fails when Dart sources are not formatted the way CI expects.
# Mirrors the path set in .github/workflows/ci.yml.
#
# Usage: bash .github/scripts/check_dart_format.sh
#        bash .github/scripts/check_dart_format.sh --fix   # write formatting

set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$root"

# Resolve the formatter through mise when available so the repo pin in
# mise.toml wins over whatever `dart` happens to lead $PATH — a globally
# activated older Flutter formats to a different style, and the pre-push
# gate then disagrees with CI for files nobody touched. Falls back to
# $PATH when mise is absent or the pinned tool is not installed via mise
# (CI's setup-flutter puts the same pinned SDK on $PATH itself).
dart_bin="$(command -v dart || true)"
if command -v mise >/dev/null 2>&1; then
  mise_dart="$(mise which dart 2>/dev/null || true)"
  if [[ -n "$mise_dart" && -x "$mise_dart" ]]; then
    dart_bin="$mise_dart"
  fi
fi

fix=0
if [[ "${1:-}" == "--fix" ]]; then
  fix=1
fi

if [[ ! -f .dart_tool/package_config.json ]]; then
  echo "check_dart_format: .dart_tool/package_config.json not found." >&2
  echo "  Run: bash .github/scripts/pub_get.sh . first." >&2
  echo "  (Without package config, Dart 3.14 defaults to language version 3.14 and reformats hundreds of files.)" >&2
  exit 1
fi

paths=(lib test)
for pkg in packages/*/; do
  case "$pkg" in
    packages/ffmpeg_kit_flutter_new/|packages/flutter_secure_storage_linux/)
      continue
      ;;
  esac
  [ -d "${pkg}lib" ] && paths+=("${pkg}lib")
  [ -d "${pkg}test" ] && paths+=("${pkg}test")
done

if [[ "$fix" -eq 1 ]]; then
  "$dart_bin" format "${paths[@]}"
  exit 0
fi

if ! "$dart_bin" format --output=none --set-exit-if-changed "${paths[@]}"; then
  echo "" >&2
  echo "check_dart_format: sources need formatting." >&2
  echo "  Fix with: bash .github/scripts/check_dart_format.sh --fix" >&2
  echo "  Then stage the reformatted files." >&2
  echo "  Local formatter: $("$dart_bin" --version 2>&1). CI formats with the Flutter pinned in mise.toml — formatter releases can disagree, so reformat with that SDK if this passes locally but fails CI (this script already prefers the mise-resolved dart when mise is available)." >&2
  exit 1
fi

echo "check_dart_format: ok"
