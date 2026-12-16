#!/usr/bin/env bash
# Regenerates build_runner and gen-l10n outputs and fails if generated
# files drift. Mirrors the codegen leg of .github/workflows/ci.yml.
#
# Only generated outputs are considered (*.g.dart, *.freezed.dart,
# lib/l10n/app_localizations*.dart, tool/untranslated_messages.json, and
# untracked files matching those patterns). Unrelated dirty docs/scripts do
# not fail the gate — that keeps the check usable locally while editing.
#
# Usage: bash .github/scripts/check_codegen_drift.sh
#        bash .github/scripts/check_codegen_drift.sh --fix
#          # regenerate and leave changes for you to commit (does not fail on drift)

set -euo pipefail

fix=0
if [[ "${1:-}" == "--fix" ]]; then
  fix=1
fi

generated_pathspecs=(
  '*.g.dart'
  '*.freezed.dart'
  '**/*.g.dart'
  '**/*.freezed.dart'
  'lib/l10n/app_localizations.dart'
  'lib/l10n/app_localizations_*.dart'
  'tool/untranslated_messages.json'
)

# A poisoned incremental cache in .dart_tool/build can make build_runner stall
# forever at 0% CPU (a warm run normally takes ~2s, a cold one ~40s). Bound
# each attempt; on a stall or failure, kill this checkout's build daemon (it
# detaches, so `timeout` alone leaves it holding the build lock), drop the
# cache, and retry once from cold. CODEGEN_TIMEOUT overrides the bound.
codegen_timeout="${CODEGEN_TIMEOUT:-240}"

kill_build_daemons() {
  local dir="$1"
  command -v pkill >/dev/null 2>&1 || return 0
  pkill -f "${dir}/.dart_tool/build/entrypoint/" 2>/dev/null || true
}

# Unset PUB_HOSTED_URL and pass --offline so `dart run` never re-resolves
# pubspec.lock against a configured mirror (e.g. ci.yml's PUB_HOSTED_URL).
# pub_get.sh has already populated .dart_tool/package_config.json against
# the lockfile's hosted source.
run_build_runner_once() {
  if command -v timeout >/dev/null 2>&1; then
    timeout --kill-after=10 "$codegen_timeout" env -u PUB_HOSTED_URL dart run --offline build_runner build </dev/null
  else
    env -u PUB_HOSTED_URL dart run --offline build_runner build </dev/null
  fi
}

build_runner_with_recovery() {
  local dir
  dir="$(pwd -P)"
  if run_build_runner_once; then
    return 0
  fi
  echo "check_codegen_drift: build_runner failed or stalled in ${dir};" \
    "discarding .dart_tool/build and retrying once from cold..." >&2
  kill_build_daemons "$dir"
  rm -rf .dart_tool/build
  run_build_runner_once
}

echo "check_codegen_drift: build_runner (root)..."
build_runner_with_recovery

root="$(pwd -P)"

for pkg in packages/*/; do
  [ -f "${pkg}pubspec.yaml" ] || continue
  if grep -qE '^[[:space:]]*build_runner:' "${pkg}pubspec.yaml"; then
    echo "check_codegen_drift: build_runner (${pkg})..."
    (cd "$pkg" && bash "$root/.github/scripts/pub_get.sh" . \
      && build_runner_with_recovery)
  fi
done

echo "check_codegen_drift: flutter gen-l10n (root)..."
env -u PUB_HOSTED_URL flutter gen-l10n

if [[ "$fix" -eq 1 ]]; then
  if ! git diff --quiet HEAD -- "${generated_pathspecs[@]}" \
    || [ -n "$(git ls-files --others --exclude-standard -- "${generated_pathspecs[@]}")" ]; then
    echo "check_codegen_drift: regenerated files differ from HEAD — stage and commit them." >&2
    git --no-pager diff --stat HEAD -- "${generated_pathspecs[@]}" || true
    untracked=$(git ls-files --others --exclude-standard -- "${generated_pathspecs[@]}" || true)
    if [ -n "$untracked" ]; then
      echo "Untracked generated files:" >&2
      echo "$untracked" >&2
    fi
    exit 0
  fi
  echo "check_codegen_drift: ok (no generated drift after --fix)"
  exit 0
fi

status=0
if ! git diff --exit-code HEAD -- "${generated_pathspecs[@]}"; then
  echo "" >&2
  echo "::error::Working tree differs from HEAD after build_runner (regenerate and commit)." >&2
  echo "check_codegen_drift: generated files differ from HEAD after build_runner." >&2
  echo "  Fix with: bash .github/scripts/check_codegen_drift.sh --fix" >&2
  echo "  Then stage and commit the regenerated generated files." >&2
  git --no-pager diff --stat HEAD -- "${generated_pathspecs[@]}" >&2 || true
  git --no-pager diff HEAD -- "${generated_pathspecs[@]}" >&2 || true
  status=1
fi

untracked=$(git ls-files --others --exclude-standard -- "${generated_pathspecs[@]}")
if [ -n "$untracked" ]; then
  echo "" >&2
  echo "::error::Unexpected untracked generated files after codegen:" >&2
  echo "check_codegen_drift: unexpected untracked generated files after codegen:" >&2
  echo "$untracked" >&2
  status=1
fi

if [[ "$status" -ne 0 ]]; then
  exit 1
fi

echo "check_codegen_drift: ok"
