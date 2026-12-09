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

cleaned=0

cleanup() {
  if [ "$cleaned" -eq 1 ]; then return; fi
  cleaned=1
  git -C "$root" worktree remove --force "$worktree" >/dev/null 2>&1 \
    || rm -rf "$worktree"
  git -C "$root" worktree prune >/dev/null 2>&1 || true
}
trap cleanup EXIT
trap 'cleanup; exit 143' INT TERM

git -C "$root" worktree add --detach "$worktree" HEAD >/dev/null

cd "$worktree"

# A fresh worktree has no .dart_tool, so this is a real resolution on every run
# rather than the no-op the main job's second `pub get` is. It goes through
# pub_get.sh for the same reason the main job does: the generator versions
# decide what build_runner writes, so a mirror re-resolution here could report
# drift that the committed lockfile never produces.
bash .github/scripts/pub_get.sh .

bash .github/scripts/check_codegen_drift.sh
