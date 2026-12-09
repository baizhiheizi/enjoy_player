#!/usr/bin/env bash
# Resolve dependencies without moving the versions pubspec.lock pins.
#
# PUB_HOSTED_URL changes pub's default hosted source, and a lockfile whose
# descriptions name pub.dev no longer matches it — so pub re-resolves and
# moves versions within their constraints. Measured on run 48188323092:
# "Changed 237 dependencies!", material_ui 1.11.1 -> 1.13.0, and the
# bottom-sheet drag behaviour that
# test/features/vocabulary/presentation/vocabulary_add_word_sheet_test.dart
# pins no longer held. CI was testing dependency versions nobody reviewed.
#
# pub's hosted cache is per source (~/.pub-cache/hosted/pub.dev/ next to
# ~/.pub-cache/hosted/pub.flutter-io.cn/), and the committed lock names
# pub.dev — so only the pub.dev side can satisfy it. The pool's snapshots were
# written by mirror-era runs that fetched into the mirror tree at re-resolved
# versions, so an offline-only attempt misses there and would fall through to a
# re-resolution that brings the bug straight back.
#
#   1. offline, PUB_HOSTED_URL unset — the cache already holds the locked
#      versions; no network, no proxy bytes
#   2. online against pub.dev — the source the lock names, so the lock is
#      honoured byte-identically even on a miss, and hosted/pub.dev/ is filled
#      so the next run takes leg 1
#   3. the mirror — only when pub.dev is unreachable; it re-resolves, so it
#      warns that the lock was not honoured
#
# usage: pub_get.sh [directory]
set -euo pipefail

dir="${1:-.}"
cd "$dir"

if env -u PUB_HOSTED_URL flutter pub get --offline; then
  exit 0
fi

echo "::warning::Offline resolution failed in $dir (cold or stale pub.dev cache);" \
  "resolving against pub.dev, the source the committed pubspec.lock names."

if env -u PUB_HOSTED_URL flutter pub get; then
  exit 0
fi

echo "::warning::pub.dev resolution failed in $dir; falling back to the mirror." \
  "pubspec.lock will not be honoured and versions may move within their" \
  "constraints."
flutter pub get
