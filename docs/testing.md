# Testing

## Commands

Cheap CI gates (format + codegen drift + path-deps governance) — run before every push that touches Dart:

```bash
bash .github/scripts/validate_ci_gates.sh
bash .github/scripts/validate_ci_gates.sh --fix             # write format + regenerate codegen
bash .github/scripts/validate_ci_gates.sh --test --coverage # + test, then enforce the coverage gate
bash .github/scripts/validate_ci_gates.sh --all             # + analyze + test + coverage gate + path packages
bash .github/scripts/validate_ci_gates.sh --test --changed-only # only the test files that exist for the lib/test sources this branch touched (vs the merge base; excludes --coverage)
```

Individual commands:

```bash
bash .github/scripts/check_dart_format.sh
bash .github/scripts/check_codegen_drift.sh
flutter test
flutter test --coverage
flutter analyze
```

After generating coverage, enforce the CI baseline locally:

```bash
bash .github/scripts/check_coverage_gate.sh coverage/lcov.info
```

CI uploads `coverage/lcov.info` to [Codecov](https://codecov.io) and fails when line coverage drops below the recorded baseline (see `MIN_COVERAGE` in `.github/scripts/check_coverage_gate.sh`, currently **32%**).

## Layout

| Area | Location |
|------|----------|
| Echo window math | `test/features/player/echo_window_test.dart` |
| PlayerController (fake engine) | `test/features/player/player_controller_test.dart` |
| Media library repository | `test/features/library/library_repository_test.dart` |
| Transcript repository + lines cache | `test/features/transcript/transcript_repository_test.dart` |
| Transcript lines provider | `test/features/transcript/transcript_lines_provider_test.dart` |
| File import (streaming hash) | `test/data/files/file_storage_test.dart` |
| Subtitle parsers | `test/data/subtitle/subtitle_parser_test.dart` |
| Sync queue + retry backoff | `test/features/sync/sync_queue_repository_test.dart`, `test/features/sync/sync_engine_test.dart` |
| Azure WAV normalization | `test/features/ai/azure_assessment_wav_normalizer_test.dart` |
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

## Pre-release (platform compile)

CI runs debug smoke builds plus **release compile** for Android (`apk` + `appbundle`), Windows (`--release`), iOS (`--release --no-codesign`), and macOS (`--release` with ad-hoc signing) — see `.github/workflows/`. Locally, before tagging:

```bash
flutter build appbundle --release   # with android/key.properties for real signing
flutter build apk --release --split-per-abi
flutter build windows --release
flutter build ios --release --no-codesign   # compile-only smoke
flutter build macos --release
flutter build ipa --release --export-options-plist=ios/ExportOptions.export.plist
```

See [packaging.md](packaging.md) for signing, FFmpeg, Inno Setup installer, and Apple release steps.

## YouTube per-platform smoke gate

Manual regression gate for every shared browser-engine (WebView/WPE) dependency bump — e.g. the `flutter_inappwebview` 6.2.0-beta.3 pin ([ADR-0091](decisions/0091-youtube-linux-playback.md)). Native browser-engine behavior (rendering, codecs, page player) is not observable in the Dart test suite, so this is the documented manual verification; it is fixed so the gate is repeatable. Execute from the feature-branch build on each platform **before merge**.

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

Recording format — one row per platform (`android | ios | macos | windows`) in the PR description:

```text
Platform: <name>   Build: <branch>@<sha>   Date: <yyyy-mm-dd>   Executor: <who>
C1..C12: pass|fail (notes on any fail)
behaviorDiff: none | <description>     # "none" required to merge
```

Merge rule: all four platforms `behaviorDiff: none` → merge proceeds. Any diff → fix, or an explicit decision records which platform accepts which risk and why (no silent trades) — the decision lands in the ADR, not in the PR thread alone.

## Guidelines

- Every behavior change needs automated coverage or a documented manual verification reason.
- Prefer **fast, deterministic** unit tests (no real `Player` in CI unless using integration harness).
- Add unit tests for pure logic, parsers, repositories, Drift DAOs, Riverpod notifiers, and bug fixes.
- Add widget or integration tests when navigation, input, localization, platform chrome, or shared UI behavior cannot be proven with unit tests alone.
- Include a performance verification note for playback, startup, scrolling, transcript rendering, sync, and media import changes.
- For playback integration, use a dedicated integration harness rather than constructing `media_kit` `Player()` directly in tests.
- After changing `@DriftDatabase` or `@Riverpod` annotations, run `dart run build_runner build` (or `bash .github/scripts/check_codegen_drift.sh --fix`) and **commit** the regenerated files before tests or push.
