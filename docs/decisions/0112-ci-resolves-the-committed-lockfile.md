# ADR-0112: CI resolves offline first so it tests the committed pubspec.lock

**Status**: Accepted (2026-12-09)
**Related**: [ADR-0097](0097-ci-dependency-cache-and-cn-mirrors.md),
[ADR-0111](0111-single-slot-ci-fan-out.md),
[docs/ci-self-hosted-runners.md](../ci-self-hosted-runners.md),
[.github/scripts/pub_get.sh](../../.github/scripts/pub_get.sh)

## Context

`main` was red on a test nobody had touched:

```
test/features/vocabulary/presentation/vocabulary_add_word_sheet_test.dart:
  a save landing after a fling-away never pops the screen
Expected: no matching candidates
  Actual: _TypeWidgetFinder:<Found 1 widget with type "VocabularyAddWordSheet">
```

It failed on four consecutive runs — the pre-change baseline (47986501100), the
pull-request run of `63bf244a` (48048627116) and two push runs on `main`
(48060363665, 48188323092) — and passed every time locally. Four runs is not a
flake, and the shape that changed between them was CI, not the app.

The cause is ADR-0097's mirror. `PUB_HOSTED_URL` changes pub's default hosted
source, and a lockfile whose descriptions name `pub.dev` no longer matches it,
so pub **re-resolves and moves versions within their constraints**. ADR-0097
recorded this as a known side-effect ("16 packages when last measured") and
`docs/ci-self-hosted-runners.md` repeats it. Run 48188323092's `Flutter pub
get` step says:

```
Resolving dependencies...
Changed 237 dependencies!
```

Reproduced locally: with `PUB_HOSTED_URL=https://pub.flutter-io.cn`,
`material_ui` moves **1.11.1 → 1.13.0** and the failing test fails at line 375,
exactly as on the pool. With the committed lock restored it passes. The
bottom-sheet drag-dismissal behaviour changed inside that minor bump, and
`PopScope(canPop: !_submitting)` — the sheet refuses to pop while a save is in
flight — is what the test's fling now runs into.

So CI was not testing the dependency set anyone reviewed. A dependency bump
that a PR does not make could red `main`, and a regression that only exists in
the versions CI resolves could pass locally forever. `flutter pub get
--enforce-lockfile` does not help: with the mirror configured it fails outright
("Unable to satisfy `pubspec.yaml` using `pubspec.lock`"), because the lock's
URLs name a source pub is no longer pointed at.

## Decision

1. **Resolve offline first, without `PUB_HOSTED_URL`.**
   [`.github/scripts/pub_get.sh`](../../.github/scripts/pub_get.sh) runs
   `env -u PUB_HOSTED_URL flutter pub get --offline`. The cache key is
   `pub-<os>-<hash(pubspec.lock)>`, so a hit already holds exactly the locked
   versions, and resolving against the lock's own source leaves
   `pubspec.lock` byte-identical. Measured: lock unchanged, no proxy bytes, and
   the failing test green.

2. **A miss falls back to the mirror and says the lock was not honoured.** The
   cold path cannot honour the lock — re-resolution is what makes it cold — so
   it emits an `::warning::` naming that versions may move within their
   constraints, then retries `pub.dev` if the mirror fails. The warning is the
   signal; it does not fail the build, because a dependency bump legitimately
   misses the cache.

3. **Every resolution in the CI job goes through it**: the app root and
   `packages/forced_alignment` in `ci.yml`, the path-package leg in
   `run_ci_fanout.sh`, the codegen worktree in `run_codegen_leg.sh`, and the
   per-package resolution inside `check_codegen_drift.sh`. The generator
   versions decide what `build_runner` writes, so a codegen leg on drifted
   versions could report drift the committed lock never produces.

4. **`pub_get.sh` is in `ci.yml`'s `PATTERN` and `paths:`**, and
   `test/ci_workflow_lane_budget_test.dart` walks it with the other CI scripts.
   A PR that edits only it would otherwise compute `relevant=false` and report
   both required checks green — the defect #1084 fixed for
   `tool/prefetch_sqlite3_libs.sh`.

## Consequences

- **CI tests the dependency set the repository commits.** The gap this closes
  is not hypothetical: it is what kept `main` red through four runs.
- **The mirror still covers cold fetches** — first run after a lock change, a
  new host, an evicted cache — and the warning makes that visible instead of
  silent.
- **A dependency bump still resolves to newest-in-constraint on CI** when the
  cache misses, because the mirror path re-resolves. That is the remaining
  half of the gap and it is not closed here: closing it needs the locked
  versions fetched from the mirror without re-resolving, which pub does not
  offer against a hosted source the lock does not name.
- **Local development is unaffected.** `validate_ci_gates.sh` and
  `check_codegen_drift.sh` now resolve offline first too, which keeps a
  developer's lock intact; the fallback covers a cold local cache.
- **The 32% coverage floor and the Codecov ratchet still measure the locked
  code**, which is now the code that was reviewed.

## Alternatives considered

- **`flutter pub get --enforce-lockfile` with the mirror.** Rejected: it fails
  outright, because the lock's descriptions name a source pub is no longer
  pointed at. Verified locally.
- **Drop `PUB_HOSTED_URL` from the CI workflows.** Rejected: it is what keeps
  a cold run off the per-GB proxy (ADR-0097), and the cold path is exactly when
  a mirror is needed.
- **Leave it and document the drift.** Rejected: the drift is what broke
  `main`, and a warning that says "versions may move" does not stop a widget
  test from failing on a minor bump nobody made.
- **Pin `material_ui` to `1.11.1` and fix the test for `1.13.0`.** Rejected:
  pinning one package treats the symptom, and the test would then assert
  behaviour that only holds on one side of a re-resolution. The lock is the
  contract; CI has to honour it.
