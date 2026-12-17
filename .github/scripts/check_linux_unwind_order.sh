#!/usr/bin/env bash
# Verify that the Linux runner binary lists libgcc_s.so.1 before
# libflutter_linux_gtk.so in ELF DT_NEEDED (ADR-0116).
#
# Usage:
#   bash .github/scripts/check_linux_unwind_order.sh <path/to/enjoy_player>
set -euo pipefail

if [[ $# -ne 1 || -z "${1:-}" ]]; then
  echo "Usage: $0 <path-to-elf-binary>" >&2
  exit 1
fi

binary="$1"
if [[ ! -f "$binary" ]]; then
  echo "error: binary not found: $binary" >&2
  exit 1
fi

if ! command -v readelf >/dev/null 2>&1; then
  echo "error: readelf is required to inspect DT_NEEDED entries" >&2
  exit 1
fi

needed_libs=()
while IFS= read -r lib; do
  [[ -n "$lib" ]] && needed_libs+=("$lib")
done < <(readelf -d "$binary" | sed -nE 's/.*\(NEEDED\).*\[([^]]+)\].*/\1/p')

if [[ ${#needed_libs[@]} -eq 0 ]]; then
  echo "error: no DT_NEEDED entries found in $binary" >&2
  exit 1
fi

libgcc_idx=0
flutter_idx=0
for i in "${!needed_libs[@]}"; do
  idx=$((i + 1))
  case "${needed_libs[$i]}" in
    libgcc_s.so.1)
      if [[ $libgcc_idx -eq 0 ]]; then
        libgcc_idx=$idx
      fi
      ;;
    libflutter_linux_gtk.so)
      if [[ $flutter_idx -eq 0 ]]; then
        flutter_idx=$idx
      fi
      ;;
  esac
done

if [[ $libgcc_idx -eq 0 ]]; then
  echo "error: libgcc_s.so.1 missing from DT_NEEDED in $binary" >&2
  exit 1
fi

if [[ $flutter_idx -eq 0 ]]; then
  echo "error: libflutter_linux_gtk.so missing from DT_NEEDED in $binary" >&2
  exit 1
fi

if [[ $libgcc_idx -ge $flutter_idx ]]; then
  echo "error: libgcc_s.so.1 (DT_NEEDED #$libgcc_idx) must precede libflutter_linux_gtk.so (DT_NEEDED #$flutter_idx) in $binary" >&2
  exit 1
fi

echo "OK: $binary DT_NEEDED order valid (libgcc_s.so.1 at #$libgcc_idx, libflutter_linux_gtk.so at #$flutter_idx)"
