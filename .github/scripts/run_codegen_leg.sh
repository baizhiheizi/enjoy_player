#!/usr/bin/env bash
# Runs the codegen drift check in a throwaway git worktree.
#
# The check regenerates *.g.dart in the working tree, and its recovery path
# discards .dart_tool/build and kills the build daemons under it when
# build_runner stalls. Beside the test legs that path is shared: every
# `flutter test` process runs the dart_build native-asset hook for
# package:sqlite3 out of the same .dart_tool/build, so a stalled codegen leg
# would delete the cache the shards are using and kill their daemons.
#
# A worktree of the same commit gives the leg its own source tree and its own
# .dart_tool, so the check keeps running inside the fan-out — in the test
# legs' shadow, costing no wall clock — without sharing anything with them.
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
worktree="$(mktemp -d "${TMPDIR:-/tmp}/codegen-leg.XXXXXX")"

cleanup() {
  git -C "$root" worktree remove --force "$worktree" >/dev/null 2>&1 \
    || rm -rf "$worktree"
  git -C "$root" worktree prune >/dev/null 2>&1 || true
}
trap cleanup EXIT

git -C "$root" worktree add --detach "$worktree" HEAD >/dev/null

cd "$worktree"
flutter pub get
bash .github/scripts/check_codegen_drift.sh
