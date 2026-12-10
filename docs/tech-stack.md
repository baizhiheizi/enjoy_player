# Tech stack

Use [`mise.toml`](../mise.toml) for the SDK pin, [`pubspec.yaml`](../pubspec.yaml) for declared dependencies, and [`pubspec.lock`](../pubspec.lock) for resolved versions. See [Architecture](architecture.md) for where they fit.

| Concern | Choice | Notes |
| --- | --- | --- |
| App and UI | Flutter/Dart, `material_ui`, `cupertino_ui` | Native Android, iOS, macOS, Windows, and Linux. [Duet](features/app-ui.md) uses shared tokens and bundled fonts. |
| State and routing | `flutter_riverpod`, `riverpod_annotation`, `go_router` | Feature notifiers and a signed-in app shell. |
| Playback | `media_kit`, `flutter_inappwebview`, `audioplayers` | Local and direct URL playback via MediaKit, YouTube via WebView, and short audio such as Craft and word pronunciation via `audioplayers`. See [player ownership](architecture.md#playback). |
| Persistence | `drift`, `drift_flutter`, `sqlite3` | Device-global settings and per-user libraries. [Cloud sync](features/sync.md) uses a persisted queue and cursor pulls. |
| File handling | `file_picker`, `path_provider`, `cross_file`, `uuid` | Prefer lasting external references and copy when needed ([ADR-0050](decisions/0050-path-linked-local-media.md)). |
| Networking and auth | `http`, `flutter_secure_storage`, `url_launcher`, `app_links` | [REST clients](api/rest-services.md), secure tokens and cached profile, system-browser PKCE and custom-scheme callbacks. |
| Speech and alignment | `record`, `packages/azure_speech`, `packages/forced_alignment`, FFmpeg | Microphone capture, native speech, and on-device word/phone alignment. See [packaging notes](packaging.md#platform-reference). |
| Localization | `flutter_localizations`, ARBs, `intl` | [`lib/l10n/`](../lib/l10n/) ships English, Chinese, Japanese, Korean, and Arabic strings (ADR-0115; Arabic mirrors chrome to RTL); [display and content language catalogs](../lib/core/application/app_language_catalog.dart) are separate and derive from one descriptor table (ADR-0090). |
| Logging | `logging` | [`logNamed`](../lib/core/logging/log.dart) and [local diagnostic export](features/diagnostics.md). |
| Codegen and analysis | `build_runner`, `drift_dev`, `riverpod_generator`, `freezed`, `json_serializable`, `flutter_lints` | See [codegen](testing.md#codegen) and [`analysis_options.yaml`](../analysis_options.yaml). |
