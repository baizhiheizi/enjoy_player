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

2. **A miss resolves against `pub.dev`, not the mirror.** pub's hosted cache is
   per source (`~/.pub-cache/hosted/pub.dev/` next to
   `~/.pub-cache/hosted/pub.flutter-io.cn/`), and the committed lock names
   `pub.dev` — so only the `pub.dev` side can satisfy it. The pool's snapshots
   were written by mirror-era runs that fetched into the mirror tree at
   re-resolved versions, so an offline-only attempt misses there. Resolving
   online against `pub.dev` honours the lock byte-identically even on a miss
   and fills `hosted/pub.dev/` so the next run takes the offline leg. The
   mirror is the last resort, for `pub.dev` being unreachable, and it warns
   that the lock was not honoured.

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
- **A dependency bump is honoured on a cache miss too.** Leg 2 resolves against
  the source the lock names, so the locked versions are what CI installs
  whether or not the cache already held them. An earlier draft of this ADR
  called that unclosable on the grounds that "pub does not offer it against a
  hosted source the lock does not name" — the premise was inverted: the lock
  names `pub.dev`, and it is only the mirror leg that cannot honour it.
- **The pub-cache key now covers the path packages' locks**
  (`hashFiles('pubspec.lock', 'packages/*/pubspec.lock')`). It hashed the root
  lock alone, so editing `packages/forced_alignment/pubspec.lock` reused a
  cache built for the old one.
- **Local development goes through the same script.** `validate_ci_gates.sh`'s
  `--packages` leg and `check_codegen_drift.sh`'s per-package leg both call
  `pub_get.sh`, so a developer with the mirror exported keeps their
  `packages/*/pubspec.lock` intact. `check_codegen_drift.sh`'s root leg
  performs no resolution of its own — it relies on whatever the caller
  resolved — so `validate_ci_gates.sh` and `ci.yml` are what keep the root
  lock honest.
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
