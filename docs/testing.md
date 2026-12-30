# Testing

## Setup

Use the Flutter SDK pinned in [`mise.toml`](../mise.toml). If you use mise, install it with `mise install` from the repo root and make sure `flutter` and `dart` resolve to that SDK (or prefix commands with `mise exec --`). See [Build from source](../README.md#build-from-source) for native build prerequisites.

Resolve dependencies from the repo root:

```bash
bash .github/scripts/pub_get.sh .
bash .github/scripts/pub_get.sh packages/forced_alignment
bash .github/scripts/pub_get.sh packages/azure_speech
```

The path-package commands resolve each package's own dependencies and dev dependencies, which root `pub get` does not load (for example, `forced_alignment`'s legacy MFCC reference package and `azure_speech`'s test/analysis setup). Run `pub_get.sh .` before formatting too: `check_dart_format.sh` fails fast without `.dart_tool/package_config.json`, because Dart 3.14 otherwise defaults to language version 3.14 and reformats unrelated files. [`pub_get.sh`](../.github/scripts/pub_get.sh) tries the local pub.dev cache first, then online pub.dev, and warns before falling back to the configured mirror. Check for unintended changes to `pubspec.lock` when diagnosing failures that differ from CI.

## Commands

For a failing test, start with the smallest file or case. `--plain-name` matches the test or group description:

```bash
flutter test test/features/player/player_controller_test.dart
flutter test test/path/to/specific_test.dart --plain-name 'test description'
```

To run only the structural guardrails (layer boundaries, zero-comment policy, banned APIs including no `class Fake*` in `lib/`, `<= 500` LOC authored `lib/` file ceiling, dead-code/l10n checks, and package lint parity):

```bash
flutter test --no-pub test/architecture/
```

After a code change, run the full app checks:

```bash
flutter analyze --no-pub
flutter test
```

If you changed a path package, also run `flutter analyze --no-pub` and its tests from its own directory. Avoid running two root `flutter test` processes at once: they write to the same `build/unit_test_assets` directory.

The [local CI helper](../.github/scripts/validate_ci_gates.sh) always checks Dart format, codegen drift, path dependency rules (including `dependency_overrides:`), and git hook tests. Run it before pushing Dart changes:

| Command | What it does |
| --- | --- |
| `bash .github/scripts/validate_ci_gates.sh` | Runs the four default gates above. |
| `bash .github/scripts/validate_ci_gates.sh --fix` | Writes formatting fixes and regenerates code. It does not add analyze or tests. |
| `bash .github/scripts/validate_ci_gates.sh --analyze` | Adds `flutter analyze --no-pub` in root, `packages/azure_speech`, and `packages/forced_alignment`. |
| `bash .github/scripts/validate_ci_gates.sh --test --changed-only` | Runs existing tests named by the `lib/` and `test/` diff against the merge base with `origin/main` (skipping `*.g.dart` and `*.freezed.dart`) plus `test/architecture/`. |
| `bash .github/scripts/validate_ci_gates.sh --test --coverage` | Runs the full app suite with coverage and checks the resulting tracefile. |
| `bash .github/scripts/validate_ci_gates.sh --all` | Adds analyze (root + path packages), full app tests with coverage, path-package tests, and the DST timezone regression case (`TZ=America/New_York REQUIRE_DST_TIMEZONE=1 flutter test --no-pub test/core/presentation/relative_day_label_test.dart`). |

To check format alone, run `bash .github/scripts/check_dart_format.sh` (add `--fix` to format). It requires `.dart_tool/package_config.json`, covers `lib/`, `test/`, and authored `packages/*/lib/` and `packages/*/test/` directories, and skips vendored `packages/ffmpeg_kit_flutter_new/` and `packages/flutter_secure_storage_linux/`.

## Codegen

Run `bash .github/scripts/check_codegen_drift.sh --fix` in the main checkout after editing generated inputs (Drift, Riverpod, JSON models in `packages/azure_speech`, or `lib/l10n/*.arb`). Freezed is retired in the root package. The script runs `build_runner` in the root and in path packages that declare it, plus `flutter gen-l10n`. For root-only regeneration, `dart run build_runner build` also works. Review the diff and commit generated `*.g.dart`, `lib/l10n/app_localizations*.dart`, and `tool/untranslated_messages.json` alongside the source; do not hand-edit them.

The script **without `--fix`** still regenerates and fails if outputs differ from `HEAD` or if new generated files are untracked. It can therefore fail while correct regenerated files are still uncommitted. Use `--fix` while editing to regenerate without that drift verdict. If a run fails or stalls, the script clears that checkout's `.dart_tool/build` cache and retries once; `CODEGEN_TIMEOUT` sets the limit per attempt where the `timeout` command is available (default 240 seconds).

Regenerate in the main checkout rather than an agent worktree: a failed `build_runner` can leave checked-in generated files missing. CI runs its drift check in a disposable worktree so its cache recovery cannot interfere with the app test leg.

## Git hooks

Install once per clone with `git config core.hooksPath .githooks`.

- [`pre-commit`](../.githooks/pre-commit) scans added lines for credentials. It blocks high-confidence matches even in tests, and exempts recognized digests from the lower-confidence shape rule. See [ADR-0104](decisions/0104-git-hook-gate-layering.md) for the exact policy.
- [`pre-push`](../.githooks/pre-push) runs the format check for relevant paths. Codegen drift and analysis are separate CI checks. The format script resolves `dart` through mise when available, so the Flutter pinned in `mise.toml` wins over a globally activated older SDK on `$PATH` (formatter releases disagree on style); `validate_ci_gates.sh` does the same for `flutter`.
- After editing either hook, run `bash .github/scripts/test_git_hooks.sh`.

## CI behavior

[`ci.yml`](../.github/workflows/ci.yml) reports **Analyze & test** and **Codegen drift** on every PR. The relevance check skips the pooled job for docs-only PRs. For relevant changes, the pooled job runs `pub_get.sh` on `.`, `packages/forced_alignment`, and `packages/azure_speech`, then runs format, path dependency (including `dependency_overrides:`) and hook checks, and analyze before starting the app suite, codegen drift, path-package suites, and the DST regression case. `packages/azure_speech` and `packages/forced_alignment` share root `analyzer.errors` and `linter.rules` parity, and `packages/azure_speech/test/**` is no longer excluded from root `analysis_options.yaml`. Use the `ci-leg-logs` artifact to inspect individual legs. See [the runner guide](ci-self-hosted-runners.md#workflows) for runner labels, triggers, and approval.

PRs run the app suite without coverage instrumentation. On matching pushes to `main` and manual runs, CI checks `coverage/lcov.info` against the [coverage floor](../.github/scripts/check_coverage_gate.sh) (excluding `*.g.dart`, `*.freezed.dart`, and `lib/l10n/app_localizations*.dart` records to match `codecov.yml`) and uploads a passing tracefile to Codecov. To check a local tracefile, run `bash .github/scripts/check_coverage_gate.sh coverage/lcov.info`.

Perf benchmark tests carry `tags: 'perf'` (or library-level `@Tags(['perf'])` in benchmark-only `*_perf_test.dart` files, leaving deterministic correctness cases enabled on default runs) and are skipped by default in both the root suite and `packages/forced_alignment`. Run them locally with `flutter test --tags perf --run-skipped` (or via [`.github/workflows/perf_tests.yml`](../.github/workflows/perf_tests.yml), which runs nightly and on manual dispatch).

## Layout

| Area | Location |
|------|----------|
| Architecture guardrails | `test/architecture/` |
| Echo window math | `test/features/player/echo_window_test.dart` |
| PlayerController (fake engine) | `test/features/player/player_controller_test.dart` |
| Media library repository | `test/features/library/library_repository_test.dart` |
| Transcript repository + lines cache | `test/features/transcript/transcript_repository_test.dart` |
| Transcript lines provider | `test/features/transcript/transcript_lines_provider_test.dart` |
| File import (streaming hash) | `test/data/files/file_storage_test.dart` |
| Subtitle parsers | `test/data/subtitle/subtitle_parser_test.dart` |
| Sync queue + retry backoff | `test/features/sync/sync_queue_repository_test.dart`, `test/features/sync/sync_engine_test.dart` |
| Azure WAV normalization | `test/features/ai/data/azure_assessment_wav_normalizer_test.dart` |
| AI service `ApiException → AppFailure` translation | `test/features/ai/chat_service_test.dart` |
| Echo PCM extraction guards | `test/features/shadow_reading/echo_segment_pcm_extractor_test.dart` |
| Sliver key index helper | `test/core/utils/sliver_key_index_test.dart` |
| App smoke (EnjoyApp) | `test/widget_test.dart` |
| Drift smoke | `test/data/db/app_database_test.dart` |
| Logging config + file sink | `test/core/logging/diagnostic_log_config_test.dart`, `test/core/logging/log_file_sink_test.dart` |

## Gallery (opt-in screenshots)

The Duet gallery ([docs/design/duet/](design/duet/README.md)) renders app screens to PNGs so they can be compared with the design boards. Plain `flutter test` skips these tests:

```bash
flutter test                                              # gallery reported as skipped
flutter test --tags gallery --run-skipped test/duet_gallery   # writes build/duet_gallery/<Board>.png
bash tool/duet_compare.sh Main DEcho                      # → build/duet_gallery/compare/<Board>.png
```

- `test/duet_gallery/gallery_support.dart` holds the board presets (desktop 1440 × 900 at 1×, compact 880 × 560 at 1×, phone 390 × 844 at 2×, plus the `store…` presets at the exact store-listing pixel sizes), the light/dark switch, and the capture. Fonts load from the bundled assets only — no network; the host's Noto CJK SC faces (when installed) are registered under every CJK fallback name the theme lists, so Chinese lines render without tofu.
- `Store…` scenes feed `assets/store/`: `bash tool/store_screenshots.sh` renders them and writes the listing files (see [landing.md § Screenshots and film](features/landing.md#screenshots-and-film)).
- `test/duet_gallery/fixtures.dart` holds the `ProviderScope` fixtures (in-memory Drift, signed-in profile, sample library) shared by the scenes.
- One test per board; the capture file name must match the board name in `docs/design/duet/renders/` so `tool/duet_compare.sh` can pair them.
- A maintainer-local prototype may exist at `test/_gallery/` (git-excluded); the committed harness does not depend on it.

## Platform build smoke

The [platform workflows](ci-self-hosted-runners.md#workflows) smoke-test Linux, Windows, Apple, and Android builds. Android has **store** and **direct** flavors; use the [Android smoke workflow](../.github/workflows/android_apk_smoke.yml) for its compile commands. Use the [packaging runbook](packaging.md#local-release-commands) for signed and distributable artifacts.

## YouTube per-platform smoke gate

Run this manual regression gate on the feature-branch build before merging a shared browser-engine dependency bump. Dart tests cannot observe native rendering, codecs, or the page player. On Linux use a host with a working WPE runtime for playback ([ADR-0091](decisions/0091-youtube-linux-playback.md), [Linux runtime setup](features/linux-platform.md#developer-setup-build-from-source)). When changing the Linux runtime or AppImage, also check the unavailable-runtime notice and browser fallback.

Checklist (identical steps on every platform):

| # | Step | Pass criterion |
|---|------|----------------|
| C1 | Open a known public YouTube video by pasting its URL | Video renders and plays (audio + video) |
| C2 | Play/pause toggle ×3 | State flips correctly, no stuck transport |
| C3 | Seek to 3 arbitrary positions | Frame + audio land on target; position readout follows |
| C4 | Change playback speed to 0.5× / 1× / 2× | Rate changes take effect; position stream continues |
| C5 | Open a video with captions; open the transcript panel | Captions fetched; language-aware selection behaves as before |
| C6 | Let a transcript track for ~60 s | Highlight follows audio as before |
| C7 | Tap a Discover feed YouTube tile | Opens and plays, no intermediate error state |
| C8 | Attempt Google sign-in navigation inside the player | Navigation cancelled; playback continues anonymously |
| C9 | Close player; reopen same video | Position resumes as before |
| C10 | Rapid open: local file ↔ YouTube ×4 | No ghost audio, no leaked surface, second open succeeds |
| C11 | Cold-start the app, hover/warm a YouTube item | Warm-up behaves as before (no new errors in diagnostic log) |
| C12 | Note any console/diagnostic errors during C1–C11 | Zero new error signatures vs. the previous release's baseline |

Record one result per platform (`android`, `ios`, `macos`, `windows`, `linux`) in the PR description:

```text
Platform: <name>   Build: <branch>@<sha>   Date: <yyyy-mm-dd>   Executor: <who>
C1..C12: pass|fail (notes on any fail)
behaviorDiff: none | <description>     # "none" required to merge
```

Merge after the platform checks show `behaviorDiff: none`. If a deliberate platform difference is accepted, record which platform differs and why in the ADR.

## Guidelines

- Every behavior change needs automated coverage or documented manual verification. Include the steps, environment, and observed result for a manual check.
- Use fast, deterministic unit tests for logic, parsers, repositories, Drift DAOs, and Riverpod notifiers. For navigation, input, localization, and shared UI behavior, use widget tests or the relevant integration harness.
- Use [`FakePlayerEngine`](../test/support/fake_player_engine.dart) for app tests and the existing playback harness for native integration. Keep direct `media_kit` player construction in its [runtime owners](architecture.md#playback).
- For user-visible hot paths, state what you expect to preserve or improve and how you demonstrated it. See [Performance measurement](perf-measurement.md).
