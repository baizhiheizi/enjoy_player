#!/usr/bin/env bash
# Local CI gate mirror for agents and humans.
# Runs the same cheap checks that fail CI most often: format + codegen drift
# + the no-new-path-deps governance gate + git hook tests.
# Optionally runs analyze / tests (with optional coverage gate), path package
# test suites, and the DST timezone regression case.
#
# Usage:
#   bash .github/scripts/validate_ci_gates.sh           # format + codegen + path-deps + hook tests
#   bash .github/scripts/validate_ci_gates.sh --fix     # auto-format + regen codegen
#   bash .github/scripts/validate_ci_gates.sh --analyze  # also flutter analyze (root + path packages)
#   bash .github/scripts/validate_ci_gates.sh --test     # also flutter test
#   bash .github/scripts/validate_ci_gates.sh --coverage # with --test: instrumented
#                                                       # + enforce coverage gate
#   bash .github/scripts/validate_ci_gates.sh --packages # with --test: also path packages
#   bash .github/scripts/validate_ci_gates.sh --changed-only  # with --test: only run
#                                                              # the test files that
#                                                              # exist for changed
#                                                              # lib/test sources plus
#                                                              # test/architecture
#                                                              # (excludes --coverage)
#   bash .github/scripts/validate_ci_gates.sh --all      # format + codegen + path-deps
#                                                       # + hook tests + analyze + test
#                                                       # + coverage + packages + DST

set -euo pipefail

fix=0
do_analyze=0
do_test=0
do_coverage=0
do_packages=0
do_dst=0
do_changed_only=0

for arg in "$@"; do
  case "$arg" in
    --fix) fix=1 ;;
    --analyze) do_analyze=1 ;;
    --test) do_test=1 ;;
    --coverage) do_coverage=1 ;;
    --packages) do_packages=1 ;;
    --changed-only) do_changed_only=1 ;;
    --all)
      do_analyze=1
      do_test=1
      do_coverage=1
      do_packages=1
      do_dst=1
      ;;
    -h|--help)
      sed -n '2,25p' "$0"
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      echo "Usage: bash .github/scripts/validate_ci_gates.sh [--fix] [--analyze] [--test] [--coverage] [--packages] [--changed-only] [--all]" >&2
      exit 2
      ;;
  esac
done

if [[ "$do_coverage" -eq 1 && "$do_test" -ne 1 ]]; then
  echo "validate_ci_gates: --coverage requires --test (or --all)." >&2
  exit 2
fi

if [[ "$do_packages" -eq 1 && "$do_test" -ne 1 ]]; then
  echo "validate_ci_gates: --packages requires --test (or --all)." >&2
  exit 2
fi

if [[ "$do_changed_only" -eq 1 && "$do_test" -ne 1 ]]; then
  echo "validate_ci_gates: --changed-only requires --test (or --all)." >&2
  exit 2
fi

if [[ "$do_changed_only" -eq 1 && "$do_coverage" -eq 1 ]]; then
  echo "validate_ci_gates: --changed-only cannot be combined with --coverage" >&2
  echo "  (a partial run cannot satisfy the whole-suite coverage gate; use" >&2
  echo "   --coverage without --changed-only, or --all)." >&2
  exit 2
fi

root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$root"

# Resolve flutter through mise when available so the repo pin in mise.toml
# wins over whatever `flutter` happens to lead $PATH (see
# check_dart_format.sh for the formatter side of the same trap). Falls back
# to $PATH when mise is absent or the pinned tool is not installed via mise.
if command -v mise >/dev/null 2>&1; then
  mise_flutter="$(mise which flutter 2>/dev/null || true)"
  if [[ -n "$mise_flutter" && -x "$mise_flutter" ]]; then
    mise_flutter_bin_dir="$(dirname "$mise_flutter")"
    if [[ -d "$mise_flutter_bin_dir" ]]; then
      export PATH="$mise_flutter_bin_dir:$PATH"
    fi
  fi
fi

if [[ "$fix" -eq 1 ]]; then
  bash .github/scripts/check_dart_format.sh --fix
  bash .github/scripts/check_codegen_drift.sh --fix
else
  bash .github/scripts/check_dart_format.sh
  bash .github/scripts/check_codegen_drift.sh
fi

# Path-deps governance: ci.yml runs this on every PR; the local mirror used
# to skip it, which let agents push PRs that the governance gate would have
# rejected. Cheap enough to always run.
bash .github/scripts/check_no_new_path_deps.sh
bash .github/scripts/test_git_hooks.sh

if [[ "$do_analyze" -eq 1 ]]; then
  echo "validate_ci_gates: flutter analyze..."
  flutter analyze --no-pub
  for pkg in packages/azure_speech packages/forced_alignment; do
    echo "validate_ci_gates: flutter analyze ($pkg)..."
    (cd "$pkg" && flutter analyze --no-pub)
  done
fi

if [[ "$do_test" -eq 1 ]]; then
  if [[ "$do_changed_only" -eq 1 ]]; then
    # Local-only speedup: run the test files that exist for the sources changed
    # since the merge-base with main. CI always runs the full suite, so a partial
    # run here can never let a regression into a PR — but it must also never
    # *report* a false pass, so a changed lib/ file with no matching test file is
    # dropped from the target list instead of being handed to `flutter test`.
    base_ref="$(git merge-base HEAD origin/main 2>/dev/null || true)"
    if [[ -z "$base_ref" ]]; then
      base_ref="origin/main"
    fi
    test_targets=()
    while IFS= read -r candidate; do
      # `flutter test <missing path>` is a hard load error, not a skip, so
      # only real files may reach the test runner. Generated sources have
      # no test twin; their behavior is covered by the test beside them.
      if [[ "$candidate" == *.g.dart || "$candidate" == *.freezed.dart ]]; then
        continue
      fi
      if [[ -f "$candidate" ]]; then
        test_targets+=("$candidate")
      fi
    done < <(
      # The braces are load-bearing: without them bash parses
      # `git diff ... || true | awk` as `git diff || (true | awk)`, which drops
      # awk/sort/filter from the pipeline and hands the reader the raw lib/ paths.
      { git diff --name-only --diff-filter=ACMR "$base_ref" -- 'lib/*.dart' 'test/*.dart' 2>/dev/null || true; } \
        | awk '
            /\.dart$/ {
              if ($0 ~ /^test\// && $0 ~ /_test\.dart$/) print
              else if ($0 ~ /^lib\//) {
                candidate = $0
                sub(/^lib\//, "test/", candidate)
                sub(/\.dart$/, "_test.dart", candidate)
                print candidate
              }
            }
          ' \
        | sort -u
    )
    if [[ -d test/architecture ]]; then
      test_targets+=(test/architecture)
    fi
    if [[ "${#test_targets[@]}" -eq 0 ]]; then
      echo "validate_ci_gates: --changed-only found no existing test targets" \
        "(skipping flutter test — run --test for the full suite)."
    else
      echo "validate_ci_gates: flutter test (changed-only, ${#test_targets[@]} target(s))..."
      flutter test "${test_targets[@]}"
    fi
  elif [[ "$do_coverage" -eq 1 ]]; then
    echo "validate_ci_gates: flutter test --coverage..."
    flutter test --coverage
    echo "validate_ci_gates: coverage gate..."
    bash .github/scripts/check_coverage_gate.sh coverage/lcov.info
  else
    echo "validate_ci_gates: flutter test..."
    flutter test
  fi
fi

if [[ "$do_packages" -eq 1 ]]; then
  echo "validate_ci_gates: path package tests..."
  set -e
  root="$(pwd -P)"
  for pkg in packages/*/; do
    if [ -d "${pkg}test" ]; then
      (cd "$pkg" && bash "$root/.github/scripts/pub_get.sh" . && flutter test --no-pub)
    fi
  done
fi

if [[ "$do_dst" -eq 1 ]]; then
  echo "validate_ci_gates: DST timezone regression test..."
  TZ=America/New_York REQUIRE_DST_TIMEZONE=1 \
    flutter test --no-pub test/core/presentation/relative_day_label_test.dart
fi

echo "validate_ci_gates: all requested gates passed"
