# AGENTS.md — Enjoy Player (Flutter)

## Start here

Use the [docs index](docs/README.md) to find the guide for the task. Read [Dart/Flutter conventions](docs/conventions.md) before editing code and the [matching feature doc](docs/features/README.md) before changing behavior.

| Task | Start with |
| --- | --- |
| Set up or build the app | [Build from source](README.md#build-from-source) and the SDK pin in [`mise.toml`](mise.toml) |
| Trace code, providers, or data | [Architecture](docs/architecture.md) and the relevant [decision record](docs/decisions/README.md) |
| Change UI | [Duet UI principles & guardrails](docs/features/app-ui.md#ui-design-principles--guardrails), [widgets and layouts](docs/features/app-ui.md), and the [design reference](docs/design/duet/README.md) |
| Reproduce a failure | [Focused tests](docs/testing.md#commands) or [runtime diagnostics](docs/features/diagnostics.md) |
| Change a language picker or alignment | [Language catalogs](docs/features/dictionary-lookup.md#languages) |
| Work on CI or releases | [Testing and CI](docs/testing.md), [runner setup](docs/ci-self-hosted-runners.md), or [packaging](docs/packaging.md) |

## Repository rules

- **Native only:** Android, iOS, macOS, Windows, and Linux. Do not add Flutter web targets, `web/` scaffolding, or `kIsWeb` branches. The static [`landing/`](landing/) site is separate.
- **Playback:** [`MediaKitPlayerEngine`](lib/features/player/application/engines/media_kit/media_kit_player_engine.dart) owns the one `media_kit` `Player` for lesson playback; YouTube uses `flutter_inappwebview`. [`RecordingPreviewPlayer`](lib/core/audio/recording_preview_player.dart) is the scoped exception for shadow-reading take previews ([ADR-0003](docs/decisions/0003-player-core-media-kit.md#scope)). Reuse these owners; leave video surfaces to [`PlayerSurfaceHost`](lib/features/player/presentation/widgets/player_surface_host.dart).
- **Persistence:** Use Drift [`AppDatabase`](lib/data/db/app_database.dart) DAOs for the app database and [`MediaRegistry`](lib/data/db/media_registry.dart) for library media reads and writes. Keep SQL in the data layer (tables, DAOs, migrations), not in UI or application code.
- **Logging, comments, and structure:** Use [`logNamed`](lib/core/logging/log.dart), never `print()`. In `lib/`, `test/`, and authored `packages/` code, `//` is for directives only, except a brief rationale line immediately preceding an `// ignore:` or `// ignore_for_file:` directive to satisfy `document_ignores`; keep `///` contract-only. Put rationale in docs or pin the invariant with a test. See the [comment policy](docs/conventions.md#comments-zero-comment-policy). Keep every authored non-generated `lib/` file `<= 500` lines and never declare `class Fake*` inside `lib/`.
- **UI:** Reuse [shared interaction primitives](docs/features/app-ui.md#widgets-reference) and follow [UI design principles & guardrails](docs/features/app-ui.md#ui-design-principles--guardrails) (flat de-boxed chrome, progressive disclosure, at most one `EnjoyButton.brand` per screen/tab, full 6-border + `filled: false` override on frameless `TextField`s, no un-width-bounded `Container(alignment:)` inside `Wrap`, and narrow/large-text/RTL verification). New pages use [`EnjoyPage`](lib/core/theme/widgets/enjoy_page.dart) with an [`EnjoyPageKind`](lib/core/layout/enjoy_page_kind.dart) and shared layout tokens. Localize user-visible copy and accessibility labels in all shipped ARBs under `lib/l10n/`.
- **Docs:** Update the matching feature guide when behavior changes. Record architectural decisions in a new ADR. Update [Duet STATUS.md](docs/design/duet/STATUS.md) when a tracked task moves. See [where to put updates](docs/README.md#maintaining-the-docs).

## Codegen

After Drift schema or annotated Riverpod, JSON model (`packages/azure_speech`), or `lib/l10n/*.arb` changes, regenerate in the main checkout with `bash .github/scripts/check_codegen_drift.sh --fix` (the script also runs `flutter gen-l10n`) and include the generated files in the same commit as the source. Freezed is retired in the root package. Never hand-edit `*.g.dart` or generated localizations, or merge with a failing **Codegen drift** check. See [codegen commands and recovery](docs/testing.md#codegen).

## Verification

- **Code changes:** Run `flutter analyze --no-pub` and `flutter test` from the root; both must pass (run `bash .github/scripts/pub_get.sh .` plus `packages/forced_alignment` and `packages/azure_speech` first — formatting also requires `.dart_tool/package_config.json`; see [testing setup](docs/testing.md#setup)). Run `flutter test --no-pub test/architecture/` for fast architectural guardrail checks. Focused tests are for iteration. When removing or renaming APIs, update callers and their tests.
- **Behavior changes:** Verify with automated tests or document manual checks and their results. For playback, startup, scrolling, transcript rendering, sync, or import, include [performance evidence](docs/perf-measurement.md).
- **Before pushing Dart changes:** Run `bash .github/scripts/validate_ci_gates.sh` (format, codegen drift, path dependencies including `dependency_overrides:`, and git hook tests). See [testing.md](docs/testing.md) for the full local checks (`--analyze`, `--all`, DST), Git hooks, and platform verification.
- **Docs-only changes:** Check links, heading anchors, commands, and `git diff --check`.
