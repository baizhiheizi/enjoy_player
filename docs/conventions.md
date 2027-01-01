# Conventions

## Layout

- Use `lib/features/<feature>/{application,data,domain,presentation}/` and keep tests near the corresponding feature under `test/`.
- Put shared infrastructure in `lib/core/` or `lib/data/`; see the [layer map](architecture.md#layer-map).

## Format and codegen (CI)

Use the [pinned SDK and format commands](testing.md#commands). Regenerate `*.g.dart` from its inputs and include the outputs in the same commit; Freezed is retired in the root package. See [codegen](testing.md#codegen).

## Naming

- Files: `snake_case.dart`
- Widgets / classes: `UpperCamelCase`
- Providers: generated `*Provider` from `@Riverpod` names

## Imports

Prefer `package:enjoy_player/...` for cross-layer imports in presentation code to avoid fragile relative paths. UI imports come from `package:material_ui/material_ui.dart` (`package:cupertino_ui/cupertino_ui.dart` for cupertino widgets); `package:flutter/material.dart` is no longer used — do not reintroduce it in new files.

## Code quality

- Domain models stay UI-free. Presentation widgets delegate state orchestration to Riverpod providers/notifiers.
- Keep every authored non-generated `lib/` file `<= 500` lines and never declare `class Fake*` in `lib/` (keep test fakes under `test/`). The [`test/architecture/`](../test/architecture/) suite enforces both alongside layer boundaries, banned APIs, dead-code/l10n checks, and package lint parity (`packages/azure_speech` and `packages/forced_alignment`).
- Fonts are bundled directly under `assets/fonts/google_fonts/` in `pubspec.yaml`; the `google_fonts` package is removed — do not reintroduce it.
- Reuse shared core and domain types at their canonical homes: [`EchoState`](../lib/core/echo/echo_state.dart), [`PlayableSource`](../lib/core/media/playable_source.dart), [`JsonMap`](../lib/core/json/json_cast.dart), [`L1Store`](../lib/core/cache/lru_store.dart), [`transcript_timeline_codec.dart`](../lib/data/subtitle/transcript_timeline_codec.dart), [`youtube_feed_api.dart`](../lib/features/discover/data/youtube_feed_api.dart), and the typed [`DictationError`](../lib/features/dictation/domain/dictation_models.dart) enum.
- Reuse the [playback owners](architecture.md#playback) and [persistence boundaries](architecture.md#persistence).
- Use [`SingleFlightGate`](../lib/core/application/single_flight_gate.dart) for generation-guarded `Future<void>` work, and [`InFlightOp<T>`](../lib/core/application/in_flight_op.dart) when concurrent callers should share one result, as in `AuthRepository.refreshSession()`. Both release a slot only while they still own it. Keep retry, cancellation, and staleness policy at the call site.

## Comments (zero-comment policy)

The codebase carries **no explanatory `//` comments** — narration ("// 2. Recognize"), section banners ("// ── Motion ──"), TODOs, review breadcrumbs ("// review on #798"), and why-essays are all banned in `lib/`, `test/`, and authored `packages/` code. The only permitted `//` comments are analyzer directives (`// ignore:`, `// ignore_for_file:`, `// coverage:ignore`) and a brief rationale line immediately preceding an `// ignore:` or `// ignore_for_file:` directive to satisfy `document_ignores`.

- **Code explains itself.** If a line needs a what-comment, rename it (`errSecDuplicateItem` over `duplicateItemStatus = -25299`), extract it into a named constant/method, or tighten its types until it doesn't. Magic values get named constants, not trailing glosses.
- **Why-knowledge lives in docs, not beside the code.** Platform quirks, concurrency invariants, and design rationale go in `docs/features/<feature>.md` or an ADR, where they are reviewed and linked; a comment anchored to one call-site rots the moment its neighbor changes. If the constraint is local and mechanical, encode it as an assertion, a named guard, or a test instead.
- **`///` dartdoc is API documentation, not explanation.** A doc comment is acceptable only when it states a contract the declaration cannot — parameter/return behavior, value ranges, cross-references. Never restate the declaration name ("/// The media id."), and never narrate process or history.
- **Never leave commented-out code** — delete it; git remembers.
- Generated files (`lib/l10n/`, `*.g.dart`) and vendored upstream forks (`packages/ffmpeg_kit_flutter_new`, `packages/flutter_secure_storage_linux`) keep their own commenting style and are exempt.

## Page layout

- Pick an [`EnjoyPageKind`](../lib/core/layout/enjoy_page_kind.dart) and use `EnjoyPage` or the same `EnjoyPageMetrics` in specialized layouts. Use [the shared width tokens](features/app-ui.md#page-layout).
- Push routes use `EnjoySubpageAppBar` (via `EnjoyPage(showBack: true)`). Primary tabs use `EditorialHeader` aligned with the body gutters.

## UI interaction

- Use `EnjoyButton` / `EnjoyIconButton` for actions, `EnjoyPressable` for custom surfaces, and `NavItemPill` for sidebar and settings-rail items. See the [Duet widget reference](features/app-ui.md#widgets-reference) and [ADR-0018](decisions/0018-shared-interactive-primitives.md).
- Route light user feedback through **`Haptics`** (`selection`, `impactMedium`, `success`, `warning`) rather than calling `HapticFeedback` directly; it honors reduced motion / platform.
- Icon-only controls should still expose **`Tooltip`** (and keyboard hints via `kbd_chip` / hotkey helpers where applicable).
- Use **`LoadingIcon`** ([`core/presentation/loading_icon.dart`](../lib/core/presentation/loading_icon.dart)) for inline busy affordances (button labels, list rows, chips) instead of hand-rolling a `SizedBox` + `CircularProgressIndicator` pair — defaults to a compact 18×18 spinner, configurable via `size` / `strokeWidth` / `color`. See [app-ui.md § Widgets reference](features/app-ui.md#widgets-reference).
- Use **`SectionLabel`** ([`core/presentation/section_label.dart`](../lib/core/presentation/section_label.dart)) for in-card section headers (icon + bold `labelLarge` text) so BYOK and other settings surfaces share the same heading rhythm. See [app-ui.md § Widgets reference](features/app-ui.md#widgets-reference).
- Follow [app-ui.md § UI design principles & guardrails](features/app-ui.md#ui-design-principles--guardrails) (enforced in part by `test/core/theme/duet_design_language_test.dart`): keep chrome flat and de-boxed, use progressive disclosure instead of persistent rule banners or resting `0` counters, keep at most one `EnjoyButton.brand` per screen or active tab, match peer control heights, guard rows/pills with `Flexible` or `Wrap` for `360px` / `1.6×` text scale (never ellipsize prices or key numbers), avoid un-width-bounded `Container(alignment:)` inside `Wrap`, and override `filled: false`, `contentPadding`, and all six borders (`InputBorder.none`) on every frameless `TextField`.
- Put UI strings, tooltips, and accessibility labels in the ARBs under [`lib/l10n/`](../lib/l10n/). Translate new keys in every shipped locale. Run `flutter gen-l10n` and check [`tool/untranslated_messages.json`](../tool/untranslated_messages.json) for missing translations. Map exceptions to localized messages.

## Logging

Use [`logNamed`](../lib/core/logging/log.dart) instead of `print()`. See [Diagnostics](features/diagnostics.md) for the log files and verbosity policy.

```dart
import 'package:enjoy_player/core/logging/log.dart';

final log = logNamed('MyFeature');
log.info('hello');
```

## Riverpod

- Long-lived globals: `@Riverpod(keepAlive: true)`
- Prefer `Notifier` and generated providers over mutable singletons; use a [manual provider](architecture.md#manual-providers) for types codegen cannot resolve.
- Keep dependencies one-way. UI watches playback state; `PlayerController` does not call into player UI.
- Keep `build()` free of side effects. Watch values to render them; use `ref.listen` for reactions. [`_EnjoyAppState.build`](../lib/app.dart) is an example: the listener keeps the last resolved locale and theme during an auth-scoped DB reload.

## Database

- Keep SQL in the data layer — Drift tables, DAOs, migrations, and repository data code — never in presentation or application code. The documented exception is the [cross-file GC probe](architecture.md#media-registry-videosaudios-seam).
- Use `AppDatabase(executor: NativeDatabase.memory())` for DAO tests (see [`app_database_test.dart`](../test/data/db/app_database_test.dart)). Use a real temporary DB file when reopen or migration behavior matters.

## REST services

Every `*Api` class under `lib/data/api/services/` follows the same shape — see [api/rest-services.md](api/rest-services.md) for the full reference. Short version:

- Extend [`RestApi`](../lib/data/api/rest_api.dart); forward the client with `super(client)`.
- Do **not** declare your own `typedef JsonMap` — import it from [`json_cast.dart`](../lib/core/json/json_cast.dart) (also re-exported by [`api_client.dart`](../lib/data/api/api_client.dart)) and use it for both request bodies and response shapes.
- Pick the right `*ApiClient` provider (`authApiClient` / `apiClient` / `aiApiClient`) for the endpoint's base URL and auth posture; do not instantiate `ApiClient` directly.
- Expose services through a `keepAlive` Riverpod provider in `services/<area>/`, never construct them in widgets.

## Testing

See [testing.md](testing.md) for the verification requirements and test locations.

## Performance

- Keep expensive file, image, transcript, database, and audio work out of `build` methods and list/grid item builders.
- Cache, stream, page, debounce, or move heavy work off the main isolate when it can block frames.
- Include a performance goal or verification note for playback, startup, scrolling, transcript rendering, sync, and media import changes.

## Sliver performance (long live lists)

Grids/lists backed by a Drift stream or an RSS refresh re-emit their full item list on every change, even when only one row changed. Without a stable key + lookup, `SliverChildBuilderDelegate` falls back to rebuilding **every visible child** on each emission.

Use a stable `ValueKey<String>` per row plus `findChildIndexCallback` so Flutter can reuse existing `Element`s instead of tearing them down.

For media-card grids, use [`mediaCardKeyedDelegate`](../lib/core/theme/widgets/media_card/helpers.dart). It uses the same prefix and ID accessor to build and look up each tile's key, independent of the grid geometry. For non-grid layouts, pair the key with the lookup directly:

```dart
SliverChildBuilderDelegate(
  (context, index) => Tile(key: ValueKey<String>('$kPrefix${items[index].id}'), ...),
  childCount: items.length,
  findChildIndexCallback: (key) => findSliverIndexByPrefixedId(
    items: items,
    key: key,
    prefix: kPrefix,
    idOf: (item) => item.id,
  ),
)
```

[`findSliverIndexByPrefixedId<T>`](../lib/core/utils/sliver_key_index.dart) looks up a key by its prefix and ID suffix. It returns `null` for the wrong key type, wrong prefix, or a missing ID. Interleaved lists must convert the returned item index to a child index that accounts for separators.

Home recents use `home-media-`, local Library video uses `local-video-`, and Discover's merged and channel feeds use `discover-feed-` and `channel-feed-`. The interleaved Library audio rows use `local-audio-`; both those rows and the narrow Discover feed list account for separators. The lookup is covered by `test/core/utils/sliver_key_index_test.dart`.

## Stream dedupe (long live streams)

Drift `watchX` queries emit a fresh list on **every** write that touches the underlying tables (or any table in the same query graph), even when the post-mapping value is identical to the previous one. A `StreamProvider` wrapping such a stream re-emits the new list to every listener, and Riverpod rebuilds the dependents — visible as redundant rebuilds for always-mounted UI (transport bar, app shell badges).

The shared [`StreamDistinctExt.distinctBy<T>`](../lib/core/utils/stream_distinct.dart) extension collapses those no-op emissions before they reach listeners. Pair it with the element-wise [`listEquals`](https://api.flutter.dev/flutter/foundation/listEquals.html) from `package:flutter/foundation.dart` — or, in files that keep no `package:flutter/` dependency (e.g. `lib/data/db/media_registry.dart`, `lib/core/network/proxy/resolved_proxy.dart`), the pure-Dart mirror [`listEquals` / `setEquals`](../lib/core/utils/list_equality.dart):

```dart
import 'package:flutter/foundation.dart';

_db.transcriptDao.watchSummariesForTarget(tt, mediaId)
    .map((rows) => rows.map(_trackFromSummary).toList())
    .distinctBy(listEquals);
```

Three rules keep the pattern cheap and correct:

1. **Define value equality on the element type.** `List` defaults to identity, so a list comparator must compare elements via their own `==` / `hashCode`. Use Flutter's `listEquals` / `setEquals` (`package:flutter/foundation.dart`), or the pure-Dart [`list_equality.dart`](../lib/core/utils/list_equality.dart) mirror in files without a `package:flutter/` import, rather than writing a private `_listEquals*` helper per feature. The two share names with foundation's — import one or the other per file, never both. Drift rows (`TranscriptRow`, `RecordingRow`, …) get `==`/`hashCode` from generated code; hand-written domain models used by dedupe (e.g. `TranscriptTrack`, `Media`, `DiscoverChannel`, `FeedEntry`, `TranscriptLine`) must override both.
2. **Keep dedupe state per subscriber.** `StreamDistinctExt` stores the "last seen" reference in the per-subscription controller so two subscribers on the same source stream each see every emission — matches Drift's per-subscriber semantics and avoids cross-talk between consumers.
3. **Forward errors and stay open.** The extension propagates upstream errors and only closes when the upstream completes, so a transient Drift error does not poison the rest of the pipeline.

Applied to:

- [`TranscriptRepository`](../lib/features/transcript/data/transcript_repository.dart) — `watchTracks` and the primary / secondary line watches dedupe in the repository; they back `allTranscriptsForMediaProvider` and `transcriptLinesForMediaProvider`.
- [`MediaRegistry`](../lib/data/db/media_registry_streams.dart) — every merged media watch, including the limited Home recents query.
- [`libraryFilteredListsProvider`](../lib/features/library/application/library_media_provider.dart) — compares the audio and video lists separately for the Library tabs.
- [`DiscoverRepository`](../lib/features/discover/data/discover_repository.dart) — `List<DiscoverChannel>` (subscriptions) and `List<FeedEntry>` (merged feed + channel feed).
- [`RecordingDao`](../lib/data/db/daos/recording_dao.dart) — `List<RecordingRow>` for shadow-reading playback state.

Most use `distinctBy(listEquals)`; id-set watches pair it with `setEquals`, and record-valued streams compare the record directly. Coverage: `test/core/utils/stream_distinct_test.dart` (first-value forward, drop-on-equal, structural equality, per-subscriber isolation, error propagation) plus per-feature `*_dedupe_test.dart` suites (transcript tracks / lines, recordings, discover).

## Caching

For a new in-memory cache, use the shared [`L1Store<K, V>`](../lib/core/cache/lru_store.dart) in `lib/core/cache/` instead of a hand-rolled `LinkedHashMap` LRU. It handles move-to-end on hit and tail eviction, and takes an optional TTL: omit `ttl` and entries expire only through LRU overflow or explicit removal, so a no-TTL store never reads the clock. Several features need this shape; do not re-implement it feature-local.

Call sites in tree (capacities are what the code uses today):

- [`AiResultCache` L1 tier](../lib/features/ai/application/ai_result_cache.dart) — 256 entries / 30 min TTL per AI modality, see [ADR-0045](decisions/0045-ai-result-cache-hierarchy.md).
- [`DiscoverRepository`](../lib/features/discover/data/discover_repository.dart) — channel-avatar URL cache, 256 entries / 6 h TTL, see [features/discover.md § Channel avatar cache](features/discover.md#channel-avatar-cache).
- [`youtubeProfiles`](../lib/features/transcript/data/youtube_profiles_provider.dart) — worker client-profile list, 1 entry / 24 h TTL.
- [`TranscriptTimelineCache`](../lib/data/subtitle/transcript_timeline_codec.dart) — decoded `timelineJson` memo, 8 rows / no TTL (invalidation is revision based: `(updatedAt, jsonLength)` guarded by the DAO's same-second upsert nudge), see [features/transcript.md](features/transcript.md).
- [`remoteThumbnailForCard`](../lib/core/utils/remote_thumbnail_url.dart) — card-artwork URL memos keyed by path or by source tuple.
- [`CraftEntryModel.fromRow`](../lib/features/craft/domain/craft_entry.dart) — decoded JSON payload memos, 128 entries.
- [`TranscriptBlurText`](../lib/features/transcript/presentation/transcript_blur_text.dart) — word-shape widths, 512 entries.

Behavior contract:

- `peek(key)` returns the value and bumps the entry to MRU; on TTL expiry it removes the entry and returns `null`.
- `peekNoTouch(key)` is the read-only probe: it returns the value without reordering LRU, so "do I have this?" checks cannot keep entries alive. Expired entries read as misses but are left in place.
- `put(key, value)` overwrites existing entries and evicts the LRU tail when at capacity.
- `invalidate(key)` and `clear()` are the only escape hatches — call them on explicit cache busts (`forceRefresh`, sign-out, schema migration).

When a feature also needs a cache that survives restarts, pair `L1Store` with a Drift-backed L2 table (see `AiResultCache` for the canonical two-tier shape). Declare that table in `app_database.dart` so its lifetime matches the user-database file.
