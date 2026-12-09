# ADR-0111: One CI job on the shared pool, legs run inside it

**Status**: Accepted (2026-12-08)
**Related**: [ADR-0105](0105-ci-test-sharding-and-host-lane-budget.md),
[ADR-0106](0106-self-hosted-ci-disk-headroom-and-job-budgets.md),
[docs/ci-self-hosted-runners.md](../ci-self-hosted-runners.md),
[.github/workflows/ci.yml](../../.github/workflows/ci.yml),
[.github/scripts/run_ci_fanout.sh](../../.github/scripts/run_ci_fanout.sh),
[.github/scripts/run_codegen_leg.sh](../../.github/scripts/run_codegen_leg.sh)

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
   compilers, not four jobs.
2. **The file partition only existed to give four jobs something to run.** One
   `flutter test` process over the whole suite compiles it once; four
   processes over four quarters compile it once in total too, at the price of
   four asset-bundle builds and four process start-ups.

A third fact arrived the first time this ran: **two root-package `flutter
test` processes must not share a workspace.** Run 48014315094 lost 62 tests to

```
Exception: Asset 'packages/material_ui/shaders/ink_sparkle.frag' does not contain
appropriate runtime stage data for current backend (SkSL).
Found stages: Vulkan
```

with **zero** occurrences in the pre-change baseline, where each shard had its
own workspace, and no reproduction from four concurrent processes in one
workspace locally (24 files, 240 files and 866 files were all green). Both
processes build their asset bundle into `build/unit_test_assets`; they can
disagree about the shader backend, and whichever writes last wins. The shards
were not the problem — sharing the directory was.

## Decision

1. **One job occupies the shared pool.** `ci.yml`'s `ci` job is the only
   `runs-on: [self-hosted, Linux, ci]` job; every leg runs inside it. A PR run
   costs one slot instead of seven and pays the checkout / pub-cache / mise /
   `pub get` setup once.

2. **The legs run in two waves, and no two root-package `flutter test`
   processes ever overlap** ([`run_ci_fanout.sh`](../../.github/scripts/run_ci_fanout.sh)):

   - **wave 1** — the whole app suite as **one** `flutter test` process, plus
     the codegen drift check in its own worktree
   - **wave 2** — the path-package suites and the DST calendar-label case

   The script waits on every pid, prints and annotates only the failing legs'
   logs, and writes a `tests` / `codegen` verdict per group. `split_test_shards.sh`
   and `merge_shard_lcov.sh` are deleted: one process needs neither a file
   partition nor a coverage union.

3. **The lane budget is one number.** `CI_TEST_LANES` (default 8) is the whole
   tester-process budget a run spends, and the true peak because wave 2 never
   overlaps wave 1. `test/ci_workflow_lane_budget_test.dart` fails if it
   exceeds 12 or if any `flutter test` leg loses its explicit `--concurrency=`
   cap.

4. **Every leg is bounded and cleaned up.** `CI_LEG_TIMEOUT` (script default
   75m, workflow sets 100m)
   wraps each leg, because `--timeout=5m` bounds a *test*, not the process: a
   leg stuck in `pub get`, in the frontend server or in a blocked isolate
   would otherwise run to the 120-minute job timeout and take every other
   leg's result with it. Each leg leads its own session (`setsid`) and an
   `EXIT`/`INT`/`TERM` trap kills the process group, because
   `cancel-in-progress` and the job timeout can both end the job mid-run and
   `CI_NICE_LEVEL` only lowers a leftover process's priority — it does not
   free a lane on a host shared with other projects.

5. **The codegen leg works on its own checkout**
   ([`run_codegen_leg.sh`](../../.github/scripts/run_codegen_leg.sh)):
   `check_codegen_drift.sh`'s recovery path discards `.dart_tool/build` and
   kills the build daemons under it when `build_runner` stalls, and that path
   is the one every `flutter test` process runs its native-asset hook out of.
   A throwaway git worktree of the same commit gives the leg its own source
   tree and its own `.dart_tool` while keeping it in wave 1's shadow.

6. **Coverage is a push-only cost with a ratchet behind it.** On a push to
   `main` the suite instruments and writes `coverage/lcov.info`; the 32% floor
   runs on the same job. On a pull request the suite runs uninstrumented:
   `--coverage` costs **74% of the test wall clock** (246 s → 428 s on the full
   suite), and what it buys on a PR is a 32% floor that a 30-point regression
   still clears — the suite measures 73.70%. `codecov.yml`'s project status
   moved from `target: 32%` to `target: auto` with a 1% threshold, so the base
   commit's coverage is the floor a `main` push has to stay within. A push
   matching no path in `paths:` uploads no report, so `auto` can fall back to
   an older baseline; the 32% floor is the backstop for that, and
   `workflow_dispatch` refreshes the baseline on demand. `patch:
   informational` is deleted — PRs upload nothing, so it could never fire.

7. **`codegen_drift.yml` is deleted.** Codegen drift is a leg of `ci`. The
   `Codegen drift` required-check name survives as a zero-step aggregate next
   to `Analyze & test`; both read the `ci` job's outputs, so a codegen-only
   failure still reports green on `Analyze & test` and red on `Codegen drift`.

8. **The relevance gate stays off the pool, in front of the job that carries
   the approval.** A `changes` job on `ubuntu-slim` lists the PR's files and
   `ci` runs only when something relevant changed. It has to sit in front:
   `ci` carries the `ci-approval` environment, so a README-only PR from an
   outside contributor would otherwise sit in **Waiting** for a reviewer with
   nothing to approve. It costs no pool slot, which is the resource this ADR
   is about.

9. **The phase order is preserved.** The format / hook-regression /
   path-dependency / `flutter analyze` gates still run first and alone, and a
   failure there still skips the legs rather than burning twenty minutes of
   pooled runner time to rediscover it.

10. **The leg logs survive the job.** Only failing legs' logs are printed, and
    a ~50-minute fan-out leaves nothing to read when a failure surfaces later
    — a shard that passed but flaked, a warning, a per-file timing. An
    `if: always()` artifact upload keeps `.ci-logs/` for a day.

## Consequences

- **Slot cost per PR run drops from ~83 to ~58 slot-minutes** — one slot held
  for one run instead of seven held for seven, with the seven setup round
  trips collapsed to one. Fewer, shorter jobs also shrink the queue that
  produced the 65.7 minute median.
- **The wall clock is longer than the lane cut suggests, and that has to be
  budgeted.** Each shard measured 16.5 minutes at `--concurrency=6`, so four
  shards are ~396 lane-minutes; at 8 lanes that is ~50 minutes of fan-out plus
  the ~8 minutes of setup and fast gates that precede it in the same job. The
  first run of this shape measured 35 minutes at 12 effective lanes. The job
  timeout is sized from that arithmetic (120 minutes), not from the 6-lane
  critical path this ADR replaces — an earlier draft carried "~25 minutes at 8
  lanes" forward and would have timed the job out on the first pool IO stall.
- **The two-wave shape costs almost nothing.** The path packages measured 22 s
  together and the DST case is a single file, so serialising them behind the
  suite adds well under a minute while keeping `CI_TEST_LANES` the true peak.
- **Failure isolation moves from the GitHub UI into the job.** One job is one
  check, so a single flaky test no longer reds its own check while the others
  report. The compensation is the per-leg log, the `::error::` annotation, the
  `$GITHUB_STEP_SUMMARY` leg table and the uploaded log artifact. A partial
  re-run is no longer possible: a flaky test costs a whole-job re-run, which
  is still cheaper in slot-minutes than the seven-job shape it replaces.
- **The `ci-approval` environment still gates the only job that executes
  repository code**, so an outside PR waits on exactly one reviewer approval —
  ADR-0105's property, with one fewer job carrying it, and with the relevance
  gate in front so an irrelevant PR never asks.
- **Concurrency inside one workspace is a shape this repo had never run.** It
  is now bounded: one root-package test process at a time, and a codegen leg
  that owns its checkout. The 62 shader failures are the reason the bound is
  structural rather than a tuning value.
- **Follow-ups this decision does not address.** The pool's file IO stalls. On
  run 47986501100 the eleven slowest test files were *all* file- or DB-IO
  tests — the six `test/data/db/migration_*` files (9–14 minutes each),
  `log_file_sink_test`, `setup_logging_test`, `prefetch_sqlite3_libs_test`,
  `video_poster_capture_service_test` — while the first pure-logic file needed
  0.3 minutes. Within one file the first `onUpgrade` case took 13.9 minutes and
  an identical second one 14 seconds, and two stalled processes in the same
  shard released within 30 ms of each other: a host-wide stall, not a per-test
  cost. `--timeout=5m` never fired on the 13.9-minute case, which is what a
  blocked isolate looks like — the timer cannot run while a native call blocks.
  None of it reproduces locally (4.5 s baseline, 6.8 s under six fsync-heavy
  writers, 3.2 s for six concurrent processes, 12.4 s with `--coverage`), so
  the migration tests are the largest *victims* of the stall rather than its
  cause, and "make them faster" is the wrong target. The repo-side lever is how
  much concurrent file IO one run puts on the host, which this ADR already
  cuts from four jobs at six lanes to one process at eight. Whether pointing
  the legs' `TMPDIR` at a tmpfs would help is a hypothesis that needs a
  measurement on the runner, not a change to make blind. The
  `main: required checks` ruleset is still **disabled**, so the gate this ADR
  preserves has no enforcement until it is re-enabled — and the Codecov ratchet
  only gates once `codecov/project` joins that ruleset.

## Alternatives considered

- **Keep the job matrix and only cap concurrency harder.** Rejected: it leaves
  seven slots and seven setup round trips on the shared pool, which is the
  resource the pool is actually short of.
- **Four shard processes in one workspace, one slot.** Rejected on evidence:
  run 48014315094 lost 62 tests to a shader-backend disagreement between
  processes sharing `build/unit_test_assets`. Four processes over four
  quarters also compile the suite four times in total and build four asset
  bundles, for no gain over one process at eight lanes.
- **Four shard processes in four worktrees, one slot.** Rejected: it keeps the
  wall clock but spends four checkouts, four `pub get` runs and four
  asset-bundle builds on a shared host, to buy per-shard failure attribution
  that the uploaded leg logs already provide.
- **Two jobs — one for gates, one for everything else.** Rejected: the gate job
  buys fast-fail, which phase ordering inside one job already provides, and it
  costs a second slot plus a second setup for a one-minute check.
- **Fold codegen drift into `ci` but keep `codegen_drift.yml` as a
  path-filtered workflow.** Rejected: the filter it used (`lib/`, `packages/`,
  pubspec) is nearly the same set `ci` already triggers on, so the workflow
  would almost always run anyway — a second slot for a check that fits inside
  the first.
- **Put the relevance gate inside the pool job.** Rejected: `ci` carries the
  `ci-approval` environment, so an irrelevant PR from an outside contributor
  would wait for a reviewer with nothing to approve. The `changes` job costs
  no pool slot.
- **Serialize CI runs with a pool-level `concurrency` group so one job can use
  12 lanes.** Rejected for now: a concurrency group allows one running and one
  pending run, so PRs would queue behind each other. If the pool ever needs
  it, `CI_TEST_LANES: '12'` plus that group is the combination.
- **Keep `--coverage` on pull requests.** Rejected: 74% of the test wall clock
  for a 32% floor against a suite measuring 73.70%.
