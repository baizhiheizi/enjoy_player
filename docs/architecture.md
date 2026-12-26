# Architecture

## Layer map

The app is [feature-first](decisions/0004-feature-first-architecture.md). Within [`lib/features/`](../lib/features/), `presentation/` renders UI, `application/` owns Riverpod state and orchestration, `domain/` holds UI-free models and decisions, and `data/` implements feature I/O. [`lib/core/`](../lib/core/) holds shared app infrastructure and UI; [`lib/data/`](../lib/data/) holds shared database, HTTP, file, and subtitle infrastructure. See [conventions.md](conventions.md) for the coding patterns.

| To trace… | Start with |
| --- | --- |
| Startup, routing, and shell | [`main.dart`](../lib/main.dart) → [`EnjoyApp`](../lib/app.dart) → [`GoRouter`](../lib/core/routing/app_router.dart) → [`RootShell`](../lib/features/player/presentation/root_shell.dart) |
| Library imports, edits, and recents | [`MediaLibraryRepository`](../lib/features/library/data/library_repository.dart), [`MediaRegistry`](../lib/data/db/media_registry.dart), [Library guide](features/library.md) |
| Open, play, seek, and restore | [`PlayerController`](../lib/features/player/application/player_controller.dart), [`PlayerOpenCoordinator`](../lib/features/player/application/player_open_coordinator.dart), [Player guide](features/player.md) |
| Transcript tracks and cue data | [`TranscriptRepository`](../lib/features/transcript/data/transcript_repository.dart), [Transcript guide](features/transcript.md) |
| Account, API, and cross-device data | [`AuthRepository`](../lib/features/auth/data/auth_repository.dart), [`ApiClient` providers](../lib/data/api/api_client_provider.dart), [`SyncEngine`](../lib/features/sync/application/sync_engine.dart) |

Shared cross-feature contracts live in `lib/core/` and `lib/data/`: [`EchoState`](../lib/core/echo/echo_state.dart), [`PlayableSource`](../lib/core/media/playable_source.dart), [`JsonMap`](../lib/core/json/json_cast.dart), [`L1Store`](../lib/core/cache/lru_store.dart), and [`transcript_timeline_codec.dart`](../lib/data/subtitle/transcript_timeline_codec.dart). Feature-scoped examples include [`youtube_feed_api.dart`](../lib/features/discover/data/youtube_feed_api.dart) and the typed [`DictationError`](../lib/features/dictation/domain/dictation_models.dart) enum. The [`test/architecture/`](../test/architecture/) suite enforces layer boundaries, zero-comment policy, banned APIs (including no `class Fake*` in `lib/`), the `<= 500` LOC authored `lib/` file ceiling, reachability and l10n checks, and package lint parity across `packages/azure_speech` and `packages/forced_alignment`.

## Routing

[`GoRouter`](../lib/core/routing/app_router.dart) gates signed-out users at sign-in and mounts signed-in app pages under [`RootShell`](../lib/features/player/presentation/root_shell.dart). The shell shares navigation and the permanent player surface; the [`PlayerDock`](../lib/features/player/presentation/widgets/player_dock.dart) is transport for the player route only ([ADR-0082](decisions/0082-home-continue-no-mini-player.md)). Unknown routes render the localized [`NotFoundScreen`](../lib/core/routing/not_found_screen.dart). See [App UI](features/app-ui.md#navigation) for route chrome.

Use [`openPlayerLaunch`](../lib/core/routing/player_navigation.dart) with a typed [`PlayerLaunchRequest`](../lib/features/player/domain/player_launch_request.dart): from a browse route it pushes so Back returns to the origin; from a player route it replaces so native stages do not stack. Vocabulary review can opt into `replacePlayerLaunch`.

## Playback

- [`PlayerController`](../lib/features/player/application/player_controller.dart) runs lesson playback through the [`PlayerEngine`](../lib/features/player/application/player_engine.dart) contract. [`MediaKitPlayerEngine`](../lib/features/player/application/engines/media_kit/media_kit_player_engine.dart) owns the single `media_kit` `Player` for local files and direct URLs. YouTube uses the `flutter_inappwebview` engine ([ADR-0015](decisions/0015-youtube-playback.md)).
- The only other `media_kit` player is [`RecordingPreviewPlayer`](../lib/core/audio/recording_preview_player.dart) for replaying shadow-reading takes and their clips without replacing the loaded lesson ([ADR-0003 scope](decisions/0003-player-core-media-kit.md#scope)).
- Opening media resolves its playable source and restores the stored `echo_sessions` row before playback. Position updates feed [`PlaybackSessionPersister`](../lib/features/player/application/playback_session_persister.dart), which debounces writes and flushes on close or media switch. See the [Player guide](features/player.md#open--close-behavior) for generation guards, engine swaps, and failure handling.

### Player surface host (ADR-0057)

[`RootShell`](../lib/features/player/presentation/root_shell.dart) mounts the single [`PlayerSurfaceHost`](../lib/features/player/presentation/widgets/player_surface_host.dart), keyed by active engine identity. Expanded, loading, and vocabulary clip viewports register [`PlayerSurfaceTarget`](../lib/features/player/presentation/widgets/player_surface_target.dart) geometry after layout and paint; the host moves the existing stage to those bounds. Feature code registers a target instead of creating its own player `Video` or `InAppWebView`.

With no target or when the surface is parked for an overlay, the host translates the YouTube WebView offscreen at its last size and unmounts the MediaKit stage. Use [Enjoy modals](../lib/core/theme/widgets/enjoy_modal.dart) on the root navigator and [`AppNotice`](../lib/core/notices/app_notice.dart) so the [overlay coordinator](../lib/core/player/player_surface_overlay_coordinator.dart) can park the surface; in-stage chrome uses `overlayBuilder`. See [ADR-0057](decisions/0057-permanent-player-surface-host.md), [ADR-0065](decisions/0065-enjoy-modals-root-navigator.md), and [ADR-0066](decisions/0066-park-player-surface-for-overlays.md).

## Persistence

Use [`AppDatabase`](../lib/data/db/app_database.dart) and its Drift DAOs ([ADR-0002](decisions/0002-persistence-drift.md)). [`appDatabaseProvider`](../lib/data/db/app_database_provider.dart) requires sign-in and opens a per-user `enjoy_player_<userId>.sqlite` file; it keeps at most two per-user instances and closes evicted ones. The separate `deviceGlobalAppDatabaseProvider` serves `enjoy_player.sqlite` for settings needed before sign-in, including API base URLs and diagnostics. `settingsDatabaseFor` routes each settings key to the database its declared `SettingsScope` selects, so bootstrap and auth never depend on the signed-in database ([ADR-0012](decisions/0012-per-user-sqlite-isolation.md), [ADR-0031](decisions/0031-login-only-access.md)).

### Drift tables (summary)

| Tables | Purpose |
| --- | --- |
| `videos`, `audios` | Library media. Linked files use `localUri`, size and mtime to check trust on open; the legacy `md5` field stores a partial SHA-256 fingerprint used to match relinks ([ADR-0050](decisions/0050-path-linked-local-media.md)). Media duration is in seconds. |
| `transcripts` | Transcript tracks per media target (`targetType` + `targetId`), each with its cue data as `timeline` JSON |
| `echo_sessions` | Playback + echo window + primary/secondary transcript ids per target |
| `recordings` | Pronunciation recordings (sync-ready); time fields `duration`, `referenceStart`, `referenceDuration` in ms, aligned with API |
| `dictations` | Dictation attempts (sync-ready) |
| `sync_queue` | Typed outbound jobs and retry state. See [Sync](features/sync.md#typed-enqueue-seam). |
| `settings` | Key/value settings, scoped per key to the user or device |
| `youtube_channel_subscriptions`, `youtube_feed_entries` | Discover subscriptions and append-only feed cache ([ADR-0046](decisions/0046-discover-feed-append-only.md)) |
| `transcript_fetch_states` | Per-target transcript fetch bookkeeping |
| `ai_cache` | Persistent AI result cache ([ADR-0045](decisions/0045-ai-result-cache-hierarchy.md)) |
| `vocabulary_items`, `vocabulary_contexts`, `vocabulary_reviews` | Word entries, contexts, and local-only review undo history |
| `craft_entries` | Synced Craft workbench entries, including rewrites, practice state, and soft-delete timestamps (added in v23) |

Use [`SyncMetadataColumns`](../lib/data/db/tables/sync_metadata.dart) for shared sync/audit columns and `LocalAuditColumns` for local-only tables that need audit fields without `serverUpdatedAt`.

### Schema upgrades

[`AppDatabase`](../lib/data/db/app_database.dart) defines `schemaVersion` (currently 25), the fresh schema, and the ordered migration steps. Upgrades from v6 onward are incremental. For an older database (< v6), write a JSON backup to `{applicationSupport}/migrations/` before dropping legacy tables. A failed backup aborts the upgrade with the old data and `user_version` intact.

Migration callbacks run on a Drift background isolate. [`drift_isolate_setup.dart`](../lib/data/db/drift_isolate_setup.dart) installs `BackgroundIsolateBinaryMessenger` so the backup can resolve `path_provider`. Check both fresh creation and upgrade of a representative old database when editing schema; see [the v23 migration test](../test/data/db/migration_23_craft_entries_test.dart), [the v25 migration test](../test/data/db/migration_25_indexes_test.dart), and [the pre-v6 backup guard test](../test/data/db/migration_pre_v6_guard_test.dart).

### Media registry (videos/audios seam)

[`MediaRegistry`](../lib/data/db/media_registry.dart) is the read/write seam over `videos` and `audios`: it maps rows to [`Media`](../lib/features/library/domain/media.dart), probes video before audio when the kind is unknown, exposes kind-specific lookups when it is known, and owns merged watches and targeted write dispatch (`updateDetails`, `updateLocalFile`, `patchDurationIfZero`, `patchVideoLanguageIfUnknown`, `clearAudioCraftProvenance`). Use `mediaRegistryProvider` for reads; keep transaction, file cleanup, orphan cleanup, and sync enqueue policy in [`MediaLibraryRepository`](../lib/features/library/data/library_repository.dart) / [`CraftLibraryRepository`](../lib/features/craft/data/craft_library_repository.dart).

Two deliberate exceptions: the sync [download](../lib/features/sync/data/sync_download_service.dart) and [upload](../lib/features/sync/data/sync_upload_service.dart) services use per-table DAO callbacks, and [app-managed file GC](../lib/data/files/app_managed_media_gc.dart) uses a tested cross-file SQLite probe for **other accounts'** databases before deleting a shared app-owned copy ([ADR-0050](decisions/0050-path-linked-local-media.md)). GC still uses the registry for the current database.

### Desktop quit hook

[`EnjoyApp`](../lib/app.dart) calls [`closeAndClearAllAppDatabases`](../lib/data/db/app_database_provider.dart) from its `AppLifecycleState.detached` observer. Keep that close explicit: the keep-alive database providers' `ref.onDispose` does not run on a normal desktop quit, and the VM can kill the Drift worker isolates mid-shutdown while they still hold prepared statements (macOS crash signature `EXC_BAD_ACCESS / sqlite3_finalize + 36`; [ADR-0002](decisions/0002-persistence-drift.md)). The close is best-effort — the VM may exit first.

## Auth, API, and sync

- **Enjoy account:** Native Google or Apple where supported, email OTP, and system-browser OAuth PKCE. Access and refresh tokens and the cached profile live in secure storage. YouTube account sign-in is separate. See [Auth and profile](features/auth.md).
- **HTTP:** Use a [`RestApi`](../lib/data/api/rest_api.dart) service and shared [`JsonMap`](../lib/core/json/json_cast.dart); choose the auth, app, or Worker client by endpoint origin and refresh behavior. See the [REST service guide](api/rest-services.md) for the provider matrix.
- **Sync:** [`SyncCtrl`](../lib/features/sync/application/sync_controller.dart) starts full sync when signed in. The engine drains typed jobs and pulls vocabulary and Craft entries. Recordings are pulled per media target on open. Remote audio/video browsing is opt-in through [Cloud library](features/cloud.md); see [Sync](features/sync.md) for cursor and conflict rules.

## Form factor & orientation (ADR-0059)

On mobile, the [`display` logical shortest side](../lib/core/platform/device_form_factor.dart) classifies phones vs tablets (≥ 600 is a tablet). Using the display instead of window metrics avoids locking a letterboxed tablet to portrait. Phones prefer portrait, tablets rotate, and desktop windows stay resizable. In [`VideoPlayerLayout`](../lib/features/player/presentation/layouts/video_player_layout.dart), **the available aspect ratio** controls stacking: `width > height` puts video and transcript side by side. The 720-width token is for chrome. See [ADR-0059](decisions/0059-phone-tablet-orientation-and-player-aspect-layout.md) and [layout tests](../test/features/player/video_player_layout_test.dart).

## Manual providers

Prefer generated Riverpod providers ([ADR-0001](decisions/0001-state-management-riverpod.md)). Keep manual providers where the generator cannot resolve a type. Examples: [library streams](../lib/features/library/application/library_media_provider.dart) and [echo-region recordings](../lib/features/shadow_reading/application/shadow_take_providers.dart) for Drift-backed streams, and [`syncEnqueueProvider`](../lib/features/sync/application/sync_providers.dart) for function-typed dependencies.

## Main-isolate performance

- Keep file I/O and expensive image analysis out of item builders. Use the Flutter DevTools CPU profiler on the UI thread when investigating startup or scroll jank. See [the library cold-start notes](features/library.md#performance-signed-in-cold-start-windows).
- For playback, startup, scrolling, transcript rendering, sync, and media import, identify a performance budget or verification path before implementation. See [performance measurement](perf-measurement.md).

## Sliver child identity (long live lists)

Grids and lists backed by a Drift stream or RSS refresh use stable `ValueKey<String>` values and `findChildIndexCallback` to reuse existing `Element`s when items move. Home recents, local Library video, and the two Discover grids share [`mediaCardKeyedDelegate`](../lib/core/theme/widgets/media_card/helpers.dart) without coupling their geometry. Other layouts can use [`findSliverIndexByPrefixedId`](../lib/core/utils/sliver_key_index.dart) directly. See [conventions.md § Sliver performance](conventions.md#sliver-performance-long-live-lists).
