#!/usr/bin/env bash
# Runs every CI leg in parallel inside a single runner slot.
#
# The shared pool's scarce resource is a runner slot, not a CPU core. One job
# that fans out internally holds one slot for the whole wall clock instead of
# one slot per leg, and pays the checkout / pub-cache / Flutter setup once
# instead of once per leg. The host lane budget (ADR-0105) is a property of
# the host, not of the job count: CI_TEST_SHARDS x CI_TEST_CONCURRENCY tester
# processes is the whole budget this script spends, whatever the leg count.
#
# Legs:
#   shard-0..N  app suite, disjoint explicit file lists (split_test_shards.sh)
#   codegen     build_runner drift check, in its own worktree (run_codegen_leg.sh)
#   packages    path-package suites
#   dst         calendar-label case under a DST timezone
#
# Every leg writes its own log; a failing leg's log is printed and annotated,
# and the rest still run (fail-fast: false, as the shard matrix had).
#
# usage: run_ci_fanout.sh
#   CI_TEST_SHARDS      shard count for the app suite        (default 4)
#   CI_TEST_CONCURRENCY tester processes per shard           (default 2)
#   CI_TEST_COVERAGE    non-empty instruments the shards and writes
#                       coverage/lcov-shard-N.info           (default off)
#   CI_NICE_LEVEL       nice level for every leg, empty=off  (default 10)
#   CI_LOG_DIR          per-leg log directory                (default .ci-logs)
#   CI_FANOUT_OUTPUT    file receiving the group results     (default $GITHUB_OUTPUT)
set -uo pipefail

shards="${CI_TEST_SHARDS:-4}"
concurrency="${CI_TEST_CONCURRENCY:-2}"
coverage="${CI_TEST_COVERAGE:-}"
nice_level="${CI_NICE_LEVEL-10}"
log_dir="${CI_LOG_DIR:-.ci-logs}"
output="${CI_FANOUT_OUTPUT:-${GITHUB_OUTPUT:-/dev/null}}"

case "$shards" in
  ''|*[!0-9]*) echo "CI_TEST_SHARDS must be a number: $shards" >&2; exit 2 ;;
esac
case "$concurrency" in
  ''|*[!0-9]*) echo "CI_TEST_CONCURRENCY must be a number: $concurrency" >&2; exit 2 ;;
esac
if [ "$shards" -lt 1 ] || [ "$concurrency" -lt 1 ]; then
  echo "CI_TEST_SHARDS and CI_TEST_CONCURRENCY must be positive" >&2
  exit 2
fi

rm -rf "$log_dir"
mkdir -p "$log_dir" coverage

lowprio=()
if [ -n "$nice_level" ] && command -v nice >/dev/null 2>&1; then
  lowprio=(nice -n "$nice_level")
fi

labels=()
groups=()
pids=()

# The workflow's concurrency group cancels an in-flight run on a new push, and
# the job timeout can terminate it mid-fan-out. Either path would otherwise
# leave the legs' flutter_tester processes and dart_build daemons holding lanes
# on a host shared with other projects — the exact resource this script exists
# to conserve, and CI_NICE_LEVEL only lowers their priority, it does not free
# anything. Each leg therefore gets its own session (setsid, so its pid is its
# process-group id) and the trap kills the whole group.
leader=()
if command -v setsid >/dev/null 2>&1; then
  leader=(setsid)
fi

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
  "${lowprio[@]+"${lowprio[@]}"}" "${leader[@]+"${leader[@]}"}" "$@" >"$log_dir/$label.log" 2>&1 &
  pids+=("$!")
  labels+=("$label")
  groups+=("$group")
}

for index in $(seq 0 $((shards - 1))); do
  files="$log_dir/shard-$index.files"
  bash .github/scripts/split_test_shards.sh "$index" "$shards" >"$files"
  if [ ! -s "$files" ]; then
    echo "::error::empty shard list for index $index; the split and CI_TEST_SHARDS disagree"
    exit 1
  fi
  if [ -n "$coverage" ]; then
    # shellcheck disable=SC2046
    spawn "shard-$index" tests flutter test $(cat "$files") --no-pub --coverage --coverage-path="coverage/lcov-shard-$index.info" --timeout=5m --concurrency="$concurrency"
  else
    # shellcheck disable=SC2046
    spawn "shard-$index" tests flutter test $(cat "$files") --no-pub --timeout=5m --concurrency="$concurrency"
  fi
done

spawn codegen codegen bash .github/scripts/run_codegen_leg.sh

spawn packages tests bash -c '
  status=0
  for pkg in packages/*/; do
    if [ -d "${pkg}test" ]; then
      (cd "$pkg" && flutter pub get \
        && flutter test --no-pub --timeout=5m --concurrency="$1") || status=1
    fi
  done
  exit "$status"
' _ "$concurrency"

spawn dst tests env TZ=America/New_York REQUIRE_DST_TIMEZONE=1 \
  flutter test test/core/presentation/relative_day_label_test.dart --no-pub --concurrency="$concurrency"

tests_status=pass
codegen_status=pass
failed_labels=()

for index in "${!pids[@]}"; do
  label="${labels[$index]}"
  if wait "${pids[$index]}"; then
    leg_status=0
  else
    leg_status=$?
  fi
  if [ "$leg_status" -ne 0 ]; then
    failed_labels+=("$label")
    if [ "${groups[$index]}" = "codegen" ]; then
      codegen_status=fail
    else
      tests_status=fail
    fi
    echo "::error::CI leg '$label' failed with exit $leg_status"
  fi
done

# Every leg has been waited on, so the trap has nothing left to kill; clearing
# the list keeps it from signalling recycled pids on the normal exit path.
pids=()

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
    for index in "${!labels[@]}"; do
      label="${labels[$index]}"
      result=pass
      for failed in "${failed_labels[@]+"${failed_labels[@]}"}"; do
        if [ "$failed" = "$label" ]; then result=fail; fi
      done
      echo "| \`$label\` | ${groups[$index]} | $result |"
    done
  } >>"$GITHUB_STEP_SUMMARY"
fi

printf 'run_ci_fanout: tests=%s codegen=%s (%d/%d legs failed)\n' \
  "$tests_status" "$codegen_status" "${#failed_labels[@]}" "${#pids[@]}"

if [ "${#failed_labels[@]}" -gt 0 ]; then
  exit 1
fi
