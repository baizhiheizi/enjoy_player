#!/usr/bin/env bash
# Runs the CI legs inside a single runner slot.
#
# The shared pool's scarce resource is a runner slot, not a CPU core. One job
# that holds one slot and parallelises *inside* a leg pays the checkout /
# pub-cache / Flutter setup once instead of once per leg. The host lane budget
# (ADR-0105) is a property of the host, not of the job count: CI_TEST_LANES
# tester processes is the whole budget this script spends, whatever the leg
# count.
#
# Two waves, because a root-package `flutter test` builds its asset bundle
# into build/unit_test_assets and two processes writing that directory can
# disagree about the shader backend — measured on run 48014315094 as 62
# failures of the form "Asset 'packages/material_ui/shaders/ink_sparkle.frag'
# does not contain appropriate runtime stage data for current backend (SkSL).
# Found stages: Vulkan", with zero occurrences when the shards ran in separate
# workspaces. So exactly one root-package `flutter test` runs at a time, and
# the fan-out never puts two in one workspace.
#
#   wave 1  suite    the whole app suite, one process, CI_TEST_LANES lanes
#           codegen  build_runner drift check, in its own worktree
#   wave 2  packages path-package suites (their own build directories)
#           dst      calendar-label case under a DST timezone
#
# Every leg writes its own log, is bounded by CI_LEG_TIMEOUT, and is killed by
# process group if the job goes away.
#
# usage: run_ci_fanout.sh
#   CI_TEST_LANES       tester processes for the app suite  (default 8)
#   CI_TEST_COVERAGE    non-empty instruments the suite and writes
#                       coverage/lcov.info                  (default off)
#   CI_LEG_TIMEOUT      per-leg wall-clock bound            (default 75m)
#   CI_NICE_LEVEL       nice level for every leg, empty=off (default 10)
#   CI_LOG_DIR          per-leg log directory               (default .ci-logs)
#   CI_FANOUT_OUTPUT    file receiving the group results    (default $GITHUB_OUTPUT)
set -uo pipefail

lanes="${CI_TEST_LANES:-8}"
coverage="${CI_TEST_COVERAGE:-}"
leg_timeout="${CI_LEG_TIMEOUT:-75m}"
nice_level="${CI_NICE_LEVEL-10}"
log_dir="${CI_LOG_DIR:-.ci-logs}"
output="${CI_FANOUT_OUTPUT:-${GITHUB_OUTPUT:-/dev/null}}"

case "$lanes" in
  ''|*[!0-9]*) echo "CI_TEST_LANES must be a number: $lanes" >&2; exit 2 ;;
esac
if [ "$lanes" -lt 1 ]; then
  echo "CI_TEST_LANES must be positive" >&2
  exit 2
fi

rm -rf "$log_dir"
mkdir -p "$log_dir" coverage

lowprio=()
if [ -n "$nice_level" ] && command -v nice >/dev/null 2>&1; then
  lowprio=(nice -n "$nice_level")
fi

# The workflow's concurrency group cancels an in-flight run on a new push, and
# the job timeout can terminate it mid-run. Either path would otherwise leave
# the legs' flutter_tester processes and dart_build daemons holding lanes on a
# host shared with other projects — the exact resource this script exists to
# conserve, and CI_NICE_LEVEL only lowers their priority, it does not free
# anything. Each leg therefore gets its own session (setsid, so its pid is its
# process-group id) and the trap kills the whole group.
leader=()
if command -v setsid >/dev/null 2>&1; then
  leader=(setsid)
fi

# --timeout=5m bounds a *test*, not the `flutter test` process: a leg stuck in
# pub get, in the frontend server or in a blocked isolate would otherwise run
# until the job timeout and take every other leg's result down with it.
bound=()
if command -v timeout >/dev/null 2>&1; then
  bound=(timeout --kill-after=30 "$leg_timeout")
fi

labels=()
groups=()
pids=()

reaped=0

cleanup() {
  if [ "$reaped" -eq 1 ]; then return; fi
  reaped=1
  for pid in "${pids[@]+"${pids[@]}"}"; do
    kill -TERM -- "-$pid" 2>/dev/null || kill -TERM "$pid" 2>/dev/null || true
  done
}
trap cleanup EXIT
trap 'cleanup; exit 143' INT TERM

spawn() {
  local label="$1" group="$2"
  shift 2
  "${lowprio[@]+"${lowprio[@]}"}" "${leader[@]+"${leader[@]}"}" \
    "${bound[@]+"${bound[@]}"}" "$@" >"$log_dir/$label.log" 2>&1 &
  pids+=("$!")
  labels+=("$label")
  groups+=("$group")
}

# Waits on every spawned leg and records the group verdicts. Leaves the pid
# list populated so an EXIT trap still has something to kill; the caller
# clears it once the wave is done.
wave_status=0

wait_wave() {
  local index label leg_status
  for index in "${!pids[@]}"; do
    label="${labels[$index]}"
    if wait "${pids[$index]}"; then
      leg_status=0
    else
      leg_status=$?
    fi
    if [ "$leg_status" -ne 0 ]; then
      failed_labels+=("$label")
      wave_status=1
      if [ "${groups[$index]}" = "codegen" ]; then
        codegen_status=fail
      else
        tests_status=fail
      fi
      echo "::error::CI leg '$label' failed with exit $leg_status"
    fi
  done
  pids=()
  labels=()
  groups=()
}

tests_status=pass
codegen_status=pass
failed_labels=()

# Flutter upgrades the first request to its test harness socket. Give each
# test process tree private loopback so requests from the host cannot race it.
# Dependency resolution and native asset prefetch run in the host network.
test_network=(bwrap --unshare-net --bind / / --dev-bind /dev /dev --)
if [ -n "$coverage" ]; then
  # shellcheck disable=SC2046
  spawn suite tests "${test_network[@]}" flutter test $(find test -name '*_test.dart' | LC_ALL=C sort) --no-pub --coverage --coverage-path=coverage/lcov.info --timeout=5m --concurrency="$lanes"
else
  # shellcheck disable=SC2046
  spawn suite tests "${test_network[@]}" flutter test $(find test -name '*_test.dart' | LC_ALL=C sort) --no-pub --timeout=5m --concurrency="$lanes"
fi
spawn codegen codegen bash .github/scripts/run_codegen_leg.sh

wait_wave

# Wave 2 runs after the suite so no two root-package `flutter test` processes
# ever share build/unit_test_assets. Both legs are small — the path packages
# measured 22 s together and the DST case is a single file — so serialising
# them behind the suite costs almost no wall clock and keeps CI_TEST_LANES the
# true peak.
spawn packages tests bash -c '
  root="$(pwd -P)"
  lanes="$1"
  shift
  status=0
  for pkg in packages/*/; do
    if [ -d "${pkg}test" ]; then
      (cd "$pkg" && bash "$root/.github/scripts/pub_get.sh" . \
        && "$@" flutter test --no-pub --timeout=5m --concurrency="$lanes") || status=1
    fi
  done
  exit "$status"
' _ "$lanes" "${test_network[@]}"

spawn dst tests env TZ=America/New_York REQUIRE_DST_TIMEZONE=1 \
  "${test_network[@]}" flutter test test/core/presentation/relative_day_label_test.dart --no-pub --concurrency="$lanes"

wait_wave

total_legs=4

if [ "${#failed_labels[@]}" -gt 0 ]; then
  for label in "${failed_labels[@]}"; do
    echo "::group::CI leg $label (failed)"
    cat "$log_dir/$label.log"
    echo "::endgroup::"
  done
fi

{
  echo "tests=$tests_status"
  echo "codegen=$codegen_status"
} >>"$output"

if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  {
    echo "### CI legs"
    echo
    echo "| leg | group | result |"
    echo "| --- | --- | --- |"
    for label in suite codegen packages dst; do
      result=pass
      for failed in "${failed_labels[@]+"${failed_labels[@]}"}"; do
        if [ "$failed" = "$label" ]; then result=fail; fi
      done
      group=tests
      if [ "$label" = "codegen" ]; then group=codegen; fi
      echo "| \`$label\` | $group | $result |"
    done
  } >>"$GITHUB_STEP_SUMMARY"
fi

printf 'run_ci_fanout: tests=%s codegen=%s (%d/%d legs failed)\n' \
  "$tests_status" "$codegen_status" "${#failed_labels[@]}" "$total_legs"

if [ "${#failed_labels[@]}" -gt 0 ]; then
  exit 1
fi
