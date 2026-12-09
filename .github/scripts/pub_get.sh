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
# The cache is keyed by hashFiles('pubspec.lock'), so a hit already holds
# exactly the locked versions: resolving offline with PUB_HOSTED_URL unset
# leaves the lockfile byte-identical and costs no proxy bytes. A miss cannot
# honour the lock and says so, because that path re-resolves by definition.
#
# usage: pub_get.sh [directory]
set -euo pipefail

dir="${1:-.}"
cd "$dir"

if env -u PUB_HOSTED_URL flutter pub get --offline; then
  exit 0
fi

echo "::warning::Offline resolution failed in $dir (cold or stale pub cache);" \
  "falling back to the mirror. pubspec.lock will not be honoured and versions" \
  "may move within their constraints."

if flutter pub get; then
  exit 0
fi

echo "::warning::Mirror dependency resolution failed in $dir; retrying with pub.dev."
PUB_HOSTED_URL=https://pub.dev flutter pub get
