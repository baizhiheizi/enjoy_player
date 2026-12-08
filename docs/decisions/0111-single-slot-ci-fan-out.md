# ADR-0111: One CI job on the shared pool, legs fanned out inside it

**Status**: Accepted (2026-12-08)
**Related**: [ADR-0105](0105-ci-test-sharding-and-host-lane-budget.md),
[ADR-0106](0106-self-hosted-ci-disk-headroom-and-job-budgets.md),
[docs/ci-self-hosted-runners.md](../ci-self-hosted-runners.md),
[.github/workflows/ci.yml](../../.github/workflows/ci.yml),
[.github/scripts/run_ci_fanout.sh](../../.github/scripts/run_ci_fanout.sh)

## Context

ADR-0105 split CI into `Analyze`, four `Test (shard n/4)` jobs,
`Path-package tests` and `Coverage & DST gates`, plus a separate
`codegen_drift.yml` workflow. That bought failure isolation and a host lane
budget, and it cost runner slots. The pool is shared with other projects, so a
slot — not a CPU core — is the scarce resource, and a PR run was spending
seven of them:

| Job | Slots | Measured duration | Median queue |
| --- | --- | --- | --- |
| `Analyze` | 1 | 4.0 min | 4.2 min |
| `Test (shard n/4)` | 4 | 16.5 min | 23.9 min |
| `Path-package tests` | 1 | 5.2 min | 30.3 min |
| `Coverage & DST gates` | 1 | 2.6 min | 37.3 min |
| `Codegen drift` (own workflow) | 1 | 5.4 min | 9.8 min |

That is ~83 slot-minutes per PR run, of which ~20 are pure setup: seven
checkouts, seven pub-cache restores (58–101 s each off the LAN cache), seven
mise resolutions and seven `flutter pub get` runs. Measured over 2026-12-01 →
12-08, CI and codegen drift alone consumed **1745 job-minutes (29.1 runner
hours)** on the Linux pool, and a PR's median wall clock was **65.7 minutes**
against roughly 25 minutes of actual work — the rest was queue. The worst
observed run waited 477 minutes for a test shard.

Two facts made the split unnecessary for the lane budget ADR-0105 protects:

1. **The budget is a property of the host, not of the job count.** What
   collapsed the host on 2026-11-13 was 24 tester processes plus two kernel
   compilers, not four jobs. Four shards at two lanes each inside one job spend
   the same eight processes.
2. **Nothing needed a separate runner to run in parallel.** `flutter test`
   processes do not contend on anything a job boundary protects: a local spike
   confirmed four concurrent `flutter test` runs in one workspace — each with
   `--no-pub` and its own `--coverage-path` — all green, with four independent
   tracefiles on disk.

## Decision

1. **One job occupies the shared pool.** `ci.yml`'s `ci` job is the only
   `runs-on: [self-hosted, Linux, ci]` job; every leg runs inside it. A PR run
   costs one slot instead of seven and pays the checkout / pub-cache / mise /
   `pub get` setup once.

2. **The legs fan out as background processes inside that job**
   ([`run_ci_fanout.sh`](../../.github/scripts/run_ci_fanout.sh)): the app
   suite's disjoint file shards, the codegen drift check, the path-package
   suites and the DST calendar-label case. The script waits on every pid
   (`fail-fast: false`, as the matrix had), prints and annotates only the
   failing legs' logs, and writes a `tests` / `codegen` verdict per group.

3. **The lane budget moves from a per-leg flag to a workflow knob.**
   `CI_TEST_SHARDS` × `CI_TEST_CONCURRENCY` is the whole tester-process budget
   one run spends, default `4 × 2 = 8`. `test/ci_workflow_lane_budget_test.dart`
   fails if the product exceeds 12 or if any `flutter test` leg loses its
   explicit `--concurrency=` cap. Raising parallelism is a one-line env change,
   not a job-count change.

4. **Every leg runs a notch below default priority** (`CI_NICE_LEVEL`, default
   `10`), because the pool is shared: a CI run must not starve another
   project's job on the same host.

5. **Coverage no longer round-trips through artifacts, and it is no longer a
   PR cost.** On a push to `main` each shard writes
   `coverage/lcov-shard-N.info` via `--coverage-path` and the job union-merges
   them with `merge_shard_lcov.sh` straight off disk. On a pull request the
   shards run uninstrumented: measured on the full suite, `--coverage` costs
   **74% of the test wall clock** (246 s → 428 s), and what it buys on a PR is
   a 32% floor that a 30-point regression still clears — the suite measures
   73.70%. The baseline moved to a ratchet instead: `codecov.yml`'s project
   status uses `target: auto` with a 1% threshold, so the base commit's
   coverage is the floor a `main` push has to stay within. The 32% floor
   survives as a hard collapse guard on the same job.

6. **`codegen_drift.yml` is deleted.** Codegen drift is a leg of `ci`. The
   `Codegen drift` required-check name survives as a zero-step aggregate, next
   to `Analyze & test`; both read the `ci` job's `relevant` / `gates` / `tests`
   / `codegen` outputs, so a codegen-only failure still reports green on
   `Analyze & test` and red on `Codegen drift`.

7. **The relevance gate moves inside the job.** The `changes` job is gone; the
   `ci` job lists the PR's files as its first step and skips every later step
   when nothing relevant changed, so a docs-only PR still reports the required
   checks from one slot held for seconds.

8. **The phase order is preserved.** The format / hook-regression /
   path-dependency / `flutter analyze` gates still run first and alone, and a
   failure there still skips the legs rather than burning twenty minutes of
   pooled runner time to rediscover it.

## Consequences

- **Slot cost per PR run drops from ~83 to ~58 slot-minutes** — one slot held
  for one run instead of seven held for seven. The seven setup round trips
  collapse to one. Fewer, shorter jobs also shrink the queue that produced the
  65.7 minute median.
- **The wall clock is longer than the lane cut suggests, and that has to be
  budgeted.** Each shard measured 16.5 minutes at `--concurrency=6`, so four
  shards are ~396 lane-minutes; at 8 lanes that is ~50 minutes of fan-out plus
  the ~8 minutes of setup and fast gates that now precede it in the same job.
  The job timeout is sized from that arithmetic (120 minutes), not from the
  6-lane critical path this ADR replaces — an earlier draft carried "~25
  minutes at 8 lanes" forward and would have timed the job out on the first
  pool IO stall, taking all four shards, the codegen leg and the path packages
  down together with no partial signal.
- **Wall clock stops being a sum of jobs.** The codegen leg, the path-package
  suites and the DST case now hide inside the test legs' wall clock instead of
  adding to it.
- **Failure isolation moves from the GitHub UI into the job.** One job is one
  check, so a single flaky shard no longer reds its own check while the others
  report. The compensation is the per-leg log, the `::error::` annotation and
  the `$GITHUB_STEP_SUMMARY` leg table the fan-out script writes. A partial
  re-run is no longer possible: a flaky shard costs a whole-job re-run, which
  is still cheaper in slot-minutes than the seven-job shape it replaces.
- **The `ci-approval` environment now gates the only job that executes
  repository code**, so an outside PR still waits on exactly one reviewer
  approval — ADR-0105's property, with one fewer job carrying it.
- **The lane budget is now a number in `env:`, not a flag in four places.** It
  is also the knob that trades wall clock against host pressure: `4 × 3 = 12`
  is the solo-run budget ADR-0105 measured, but two concurrent PRs would then
  put 24 processes on the host, which is the collapse it exists to prevent.
  The default stays at 8 for that reason.
- **Concurrency inside one workspace is a new shape for this repo.** The local
  spike was green, but four `flutter test` processes share `.dart_tool`; if a
  future Flutter version serialises something there, `CI_TEST_SHARDS` is the
  dial that resolves it without touching the workflow.
- **Follow-ups this decision does not address.** The pool's file IO stalls. On
  run 47986501100 the eleven slowest test files were *all* file- or DB-IO
  tests — the six `test/data/db/migration_*` files (9–14 minutes each),
  `log_file_sink_test`, `setup_logging_test`, `prefetch_sqlite3_libs_test`,
  `video_poster_capture_service_test` — while the first pure-logic file
  needed 0.3 minutes. Within one file the first `onUpgrade` case took 13.9
  minutes and an identical second one 14 seconds, and two stalled processes in
  the same shard released within 30 ms of each other: a host-wide stall, not a
  per-test cost. `--timeout=5m` never fired on the 13.9-minute case, which is
  what a blocked isolate looks like — the timer cannot run while a native call
  blocks. None of it reproduces locally (4.5 s baseline, 6.8 s under six
  fsync-heavy writers, 3.2 s for six concurrent processes, 12.4 s with
  `--coverage`), so the migration tests are the largest *victims* of the stall
  rather than its cause, and "make them faster" is the wrong target. The
  repo-side lever is how much concurrent file IO one run puts on the host,
  which this ADR already cuts from four jobs at six lanes to four shards at
  two. Whether pointing the legs' `TMPDIR` at a tmpfs would help is a
  hypothesis that needs a measurement on the runner, not a change to make
  blind. The `main: required checks` ruleset is still **disabled**, so the
  gate this ADR preserves has no enforcement until it is re-enabled — and the
  Codecov ratchet only gates once `codecov/project` joins that ruleset.

## Alternatives considered

- **Keep the job matrix and only cap concurrency harder.** Rejected: it leaves
  seven slots and seven setup round trips on the shared pool, which is the
  resource the pool is actually short of.
- **Two jobs — one for gates, one for everything else.** Rejected: the gate job
  buys fast-fail, which phase ordering inside one job already provides, and it
  costs a second slot plus a second setup for a four-minute check.
- **Fold codegen drift into `ci` but keep `codegen_drift.yml` as a
  path-filtered workflow.** Rejected: the filter it used (`lib/`, `packages/`,
  pubspec) is nearly the same set `ci` already triggers on, so the workflow
  would almost always run anyway — a second slot for a check that fits inside
  the first.
- **Run the whole suite as one `flutter test` at `--concurrency=12` instead of
  four shards.** Rejected: it is the fastest shape on a quiet host, but it
  spends the entire solo budget in one job, so any second concurrent PR
  recreates the 24-process collapse; it also loses the per-shard failure
  attribution the fan-out keeps.
- **Serialize CI runs with a pool-level `concurrency` group so one job can use
  12 lanes.** Rejected for now: a concurrency group allows one running and one
  pending run, so PRs would queue behind each other. If the pool ever needs
  it, `CI_TEST_CONCURRENCY: '3'` plus that group is the combination.
- **Move coverage to `main` pushes in the same change.** Adopted — see decision
  5. It was rejected in the first draft of this ADR as a gate weakening; the
  measurement changed that. `--coverage` costs 74% of the test wall clock
  (246 s → 428 s on the full suite), and the gate it buys on a PR is a 32%
  floor against a suite that measures 73.70%, so a 30-point regression clears
  it. `codecov.yml`'s `target: auto` with a 1% threshold measures against the
  base commit instead, which is a stronger gate on `main` than the fixed
  target ever was on a PR. The 32% floor stays on the same job as a hard
  collapse guard, and the `coverage` job output carries its verdict into the
  `Analyze & test` aggregate so a floor failure reds a required check rather
  than only the non-required `CI` one.
