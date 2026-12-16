# Performance measurement

How to verify a change to a user-visible hot path: playback, startup, scrolling, transcript rendering, sync, or media import. [testing.md](testing.md) covers commands and CI; [architecture.md](architecture.md#main-isolate-performance) covers the main-isolate rules.

## Prefer structural tests over wall-clock timings

CI runs on shared runners, so wall-clock comparisons are noisy. Prove a performance property with a deterministic assertion and keep timing for local investigation with the Flutter DevTools CPU profiler on the UI thread.

| Instead of… | Assert… |
| --- | --- |
| Timing a rebuild | The number of stream emissions, or that a widget instance is `identical` across a change |
| Racing concurrent calls | Method entry and completion counts behind a `Completer` barrier |
| Measuring frame times while scrolling | A 10k-item list builds, flings, and leaves `tester.takeException()` null |
| Trusting a dedupe chain | `==` / `hashCode` field coverage on the element type |
| Timing a memoized derivation | A call counter that stays at one per distinct input |

## Patterns

Each pattern links to a real test to copy from.

### Value equality

A dedupe chain is only as good as the element type's `==` / `hashCode`. Pin them field by field so a new field cannot silently break deduplication. Drift rows get both from generated code; hand-written domain models used by `distinctBy` must override both.

From [`discover_dedupe_test.dart`](../test/features/discover/discover_dedupe_test.dart):

```dart
expect(a, equals(b));
expect(a.hashCode, equals(b.hashCode));
expect(a, isNot(equals(renamed)));
```

### Stream emission counting

Drift watch streams re-emit on any write to a queried table. The repository dedupes lists that did not change; prove both halves, because a dedupe that never emits is a bug.

From the same file, with `NativeDatabase.memory()`:

```dart
final emissions = <List<DiscoverChannel>>[];
final sub = repo.watchSubscriptions().listen(emissions.add);

await Future<void>.delayed(const Duration(milliseconds: 50));
final baseline = emissions.length;
expect(baseline, greaterThanOrEqualTo(1));

await db.youtubeChannelSubscriptionDao.touchLastFetched(
  channelId,
  DateTime.utc(2024, 3, 1),
);
await Future<void>.delayed(const Duration(milliseconds: 50));
expect(emissions.length, lessThanOrEqualTo(baseline + 2));

await db.youtubeChannelSubscriptionDao.updateDisplayName(channelId, 'TED Talks');
await Future<void>.delayed(const Duration(milliseconds: 100));
expect(emissions.length, greaterThan(baseline));
expect(emissions.last.first.displayName, 'TED Talks');

await sub.cancel();
```

Assert on the emission count and on the last emission's contents. Use [`distinctBy`](../lib/core/utils/stream_distinct.dart) with a structural comparator such as `listEquals`; see [conventions.md](conventions.md#stream-dedupe-long-live-streams).

### Barrier-controlled double (single flight)

To prove that concurrent callers share one in-flight operation, stall the operation with a `Completer` and count entries and completions.

From [`discover_refresh_single_flight_test.dart`](../test/features/discover/discover_refresh_single_flight_test.dart). The test subclass overrides `refreshFeeds` and is injected with `discoverRepositoryProvider.overrideWithValue`:

```dart
int refreshCallCount = 0;
int refreshCompleteCount = 0;
Completer<void> barrier = Completer<void>();

@override
Future<DiscoverRefreshResult> refreshFeeds({bool force = false}) async {
  refreshCallCount++;
  await barrier.future;
  refreshCompleteCount++;
  return const DiscoverRefreshResult(
    refreshedChannels: 0,
    failedChannelIds: [],
  );
}
```

```dart
final first = notifier.refresh();
await Future<void>.delayed(Duration.zero);
final second = notifier.refresh();

expect(repo.refreshCallCount, 1);
repo.barrier.complete();
expect(await first, same(await second));
expect(repo.refreshCompleteCount, 1);
```

Also assert that the next call after completion starts normally, as the second test in that file does. Reuse [`InFlightOp<T>`](../lib/core/application/in_flight_op.dart) or [`SingleFlightGate`](../lib/core/application/single_flight_gate.dart) for the production guard instead of hand-rolling a slot.

### Large-list widget stress

For scroll performance, build the worst realistic list, fling it, and assert that the tree survives.

From [`transcript_blur_long_list_perf_test.dart`](../test/features/transcript/transcript_blur_long_list_perf_test.dart), which pumps 10,000 `TranscriptLineTile`s with blur on:

```dart
final first = tester
    .widgetList<TranscriptBlurText>(find.byType(TranscriptBlurText))
    .first;
expect(first.revealed, isFalse);

await tester.fling(find.byType(ListView), const Offset(0, -4000), 8000);
await tester.pumpAndSettle();
expect(tester.takeException(), isNull);
```

`tester.takeException()` is the load-bearing assertion: layout overflows, disposed-listener errors, and unbounded-constraint crashes all surface there.

## What to check per layer

| Change | Structural check |
| --- | --- |
| Drift DAO stream or repository watch | Emission counts after a no-op write and after a real change |
| Domain model used by `distinctBy`, sets, or map keys | `==` / `hashCode` field coverage |
| Riverpod notifier that must not overlap work | Single-flight entry and completion counts, including the guard reset |
| List or grid widget | Large-list build, fling, `takeException()` |
| A memo or cache on a hot path | One derivation per distinct input; LRU eviction and TTL behavior; a differential test against the unmemoized derivation |
| Sliver list backed by a live stream | Stable keys and `findChildIndexCallback` — [conventions.md](conventions.md#sliver-performance-long-live-lists) |
| Formatter construction in a build path | The shared `cachedDateFormat` / `cachedNumberFormat` helpers — [app-ui.md](features/app-ui.md#localization-formatters) |

## Local-only microbenchmarks

When no structural proxy fits, add a timing test that is skipped by default. In [`subtitle_parser_perf_test.dart`](../test/data/subtitle/subtitle_parser_perf_test.dart):

- Generate the input deterministically (for example 5,000 cues) and warm up once before timing.
- Keep the assertion at an order-of-magnitude ceiling so it fails on a real regression, not runner noise.
- Mark it `skip: 'Local-only microbenchmark; run with --run-skipped.'` so CI never gates on its number. Existing benches report their numbers with `print` behind `// ignore: avoid_print`.

Run one explicitly:

```bash
flutter test test/data/subtitle/subtitle_parser_perf_test.dart --run-skipped
```

A/B benches compare an old and a new implementation through the same harness. They select the arm with a `*_BENCH_MODE` environment variable, such as `CRAFT_FROMROW_BENCH_MODE=legacy|memo`; check the test for the accepted values. Give both arms the same sink so the work cannot be optimized away differently, and run each arm in a fresh process.

## Reference tests

| Test | What it pins |
| --- | --- |
| [`discover_dedupe_test.dart`](../test/features/discover/discover_dedupe_test.dart) | `FeedEntry` / `DiscoverChannel` equality; subscription and timeline emission dedupe |
| [`discover_refresh_single_flight_test.dart`](../test/features/discover/discover_refresh_single_flight_test.dart) | `DiscoverRefreshState` single flight behind a barrier |
| [`transcript_blur_long_list_perf_test.dart`](../test/features/transcript/transcript_blur_long_list_perf_test.dart) | 10k-line transcript scroll with blur on |
| [`transcript_lines_provider_dedupe_test.dart`](../test/features/transcript/transcript_lines_provider_dedupe_test.dart), [`transcript_tracks_dedupe_test.dart`](../test/features/transcript/transcript_tracks_dedupe_test.dart), [`recording_dao_dedupe_test.dart`](../test/data/db/recording_dao_dedupe_test.dart) | More emission-counting coverage |
| [`subtitle_parser_perf_test.dart`](../test/data/subtitle/subtitle_parser_perf_test.dart) | SRT parse at 5,000 cues, line-ending equivalence, timing ceiling |
| [`ipa_mapping_perf_test.dart`](../test/data/subtitle/ipa_mapping_perf_test.dart) | Familiar-form IPA derivation: golden vectors and longest-match semantics |
| [`transcript_word_ipa_perf_test.dart`](../test/data/subtitle/transcript_word_ipa_perf_test.dart) | Familiar-form IPA memoization on visible-window rebuilds |
| [`transcript_timeline_character_count_test.dart`](../test/features/transcript/transcript_timeline_character_count_test.dart), [`transcript_timeline_character_count_perf_test.dart`](../test/features/transcript/transcript_timeline_character_count_perf_test.dart) | Timeline revision character count against a rune count |
| [`transcript_recording_counts_perf_test.dart`](../test/features/transcript/transcript_recording_counts_perf_test.dart) | Recording overlap counts against the nested scan |
| [`transcript_plain_cue_text_perf_test.dart`](../test/features/transcript/transcript_plain_cue_text_perf_test.dart) | Plain cue text derivation: one derivation per tile build; parser equivalence |
| [`transcript_cue_id_perf_test.dart`](../test/features/transcript/transcript_cue_id_perf_test.dart) | `cueIdFor` memoization and equivalence |
| [`transcript_echo_region_card_rebuild_perf_test.dart`](../test/features/transcript/transcript_echo_region_card_rebuild_perf_test.dart) | Echo-region card tile reuse per interaction |
| [`auto_translate_source_key_perf_test.dart`](../test/features/transcript/auto_translate_source_key_perf_test.dart) | Auto-translate source-key memoization |
| [`media_open_target_type_probe_perf_test.dart`](../test/features/transcript/media_open_target_type_probe_perf_test.dart), [`media_open_line_track_probe_perf_test.dart`](../test/features/transcript/media_open_line_track_probe_perf_test.dart) | Per-open providers share one target-type resolution |
| [`asr_timeline_builder_perf_test.dart`](../test/features/asr/domain/asr_timeline_builder_perf_test.dart) | `buildAsrTranscriptLines` grouping against the legacy derivation |
| [`pitch_contour_runs_perf_test.dart`](../test/features/shadow_reading/pitch_contour_runs_perf_test.dart) | `pitchContourRuns` memoization over dropout and octave-error corpora |
| [`pronunciation_score_parse_perf_test.dart`](../test/features/shadow_reading/pronunciation_score_parse_perf_test.dart) | Take-row pronunciation-score fallback memo |
| [`sentence_ruler_test.dart`](../test/features/player/presentation/widgets/sentence_ruler_test.dart) | The scrubber's elapsed label and static track layer avoid per-tick repaint |
| [`root_shell_overlay_scope_test.dart`](../test/features/player/presentation/root_shell_overlay_scope_test.dart), [`player_surface_overlay_churn_test.dart`](../test/features/player/presentation/widgets/player_surface_overlay_churn_test.dart), [`youtube_video_stage_scope_test.dart`](../test/features/player/presentation/widgets/youtube_video_stage_scope_test.dart) | Widget-instance identity as a rebuild counter |
| [`player_position_tracker_perf_test.dart`](../test/features/player/application/player_position_tracker_perf_test.dart) | The position-tick provider read does not rebuild a family member per tick |
| [`format_rate_core_perf_test.dart`](../test/features/player/presentation/widgets/format_rate_core_perf_test.dart) | `formatRateCore` without a per-call `RegExp` |
| [`vocabulary_explanation_decode_perf_test.dart`](../test/features/vocabulary/vocabulary_explanation_decode_perf_test.dart) | Explanation decode and markdown parse memos |
| [`vocabulary_due_preview_perf_test.dart`](../test/features/vocabulary/vocabulary_due_preview_perf_test.dart), [`vocabulary_review_options_perf_test.dart`](../test/features/vocabulary/vocabulary_review_options_perf_test.dart) | Review-tab counts come from shared providers, not per-rebuild queue builds |
| [`vocabulary_context_builder_perf_test.dart`](../test/features/lookup/application/vocabulary_context_builder_perf_test.dart) | `resolveVocabularyContextSpan` resolves once per lookup open |
| [`vocabulary_item_dao_test.dart`](../test/data/db/daos/vocabulary_item_dao_test.dart), [`vocabulary_item_dao_perf_test.dart`](../test/data/db/daos/vocabulary_item_dao_perf_test.dart) | `watchDueCount` as a SQL aggregate instead of a full-table scan |
| [`vocabulary_normalize_perf_test.dart`](../test/features/vocabulary/vocabulary_normalize_perf_test.dart) | `normalizeWord` with a hoisted `RegExp` |
| [`lookup_credits_reporting_test.dart`](../test/features/lookup/presentation/lookup_credits_reporting_test.dart) | Credits-summary fetch count per result or error token |
| [`craft_text_gate_perf_test.dart`](../test/features/craft/domain/craft_text_gate_perf_test.dart) | Craft per-rebuild text gates against scan-based equivalents |
| [`craft_entry_decode_memo_test.dart`](../test/features/craft/domain/craft_entry_decode_memo_test.dart), [`craft_rebuild_perf_test.dart`](../test/features/craft/domain/craft_rebuild_perf_test.dart) | Craft row decode memos and the A/B rebuild benches |
| [`youtube_upload_retry_payload_perf_test.dart`](../test/features/sync/domain/youtube_upload_retry_payload_perf_test.dart) | `SyncYoutubeUploadRetry.processRetry` passes the stored payload through |
| [`cached_date_format_test.dart`](../test/core/format/cached_date_format_test.dart), [`cached_number_format_test.dart`](../test/core/format/cached_number_format_test.dart) | Instance identity per cache key and byte-identical output |
| [`date_format_caches_shapes_test.dart`](../test/core/presentation/date_format_caches_shapes_test.dart), [`subscription_status_card_perf_test.dart`](../test/features/subscription/presentation/widgets/subscription_status_card_perf_test.dart), [`balance_to_credits_perf_test.dart`](../test/features/subscription/presentation/widgets/balance_to_credits_perf_test.dart) | Dated and currency surfaces match fresh `DateFormat` / `NumberFormat` constructions |
| [`relative_day_label_perf_test.dart`](../test/core/presentation/relative_day_label_perf_test.dart) | `relativeDayLabel` through the shared date cache |
| [`language_code_label_perf_test.dart`](../test/core/presentation/language_code_label_perf_test.dart) | `languageCodeLabel` without a per-call `RegExp` |
| [`remote_thumbnail_url_perf_test.dart`](../test/core/utils/remote_thumbnail_url_perf_test.dart) | `remoteThumbnailForCard` content-keyed memos |
| [`loading_icon_perf_test.dart`](../test/core/presentation/loading_icon_perf_test.dart) | `LoadingIcon` keeps its `Paint` objects across paints |
| [`network_proxy_settings_perf_test.dart`](../test/core/network/proxy/network_proxy_settings_perf_test.dart) | `NetworkProxySettings.build` reads settings in one batched query |
| [`settings_dao_test.dart`](../test/data/db/daos/settings_dao_test.dart) | `SettingsDao.writeSettings` writes in one batch |
| [`mfcc_extractor_test.dart`](../packages/forced_alignment/test/mfcc_extractor_test.dart), [`mfcc_extractor_perf_test.dart`](../packages/forced_alignment/test/mfcc_extractor_perf_test.dart) | Forced-alignment MFCC extractor against its boxed oracle |
| [`json_bytes_decode_perf_test.dart`](../test/data/api/json_bytes_decode_perf_test.dart) | Sync JSON UTF-8 bytes decode and camelCase conversion A/B bench (`JSON_DECODE_BENCH_MODE`) |
| [`pcm16k_wav_stream_perf_test.dart`](../test/data/audio/pcm16k_wav_stream_perf_test.dart) | Chunked streaming WAV decode vs `readAsBytesSync` (`PCM16K_WAV_BENCH_MODE`) |
| [`file_storage_dedupe_perf_test.dart`](../test/data/files/file_storage_dedupe_perf_test.dart) | Duplicate 16MB ephemeral file import deduplication ceiling |
| [`subtitle_markup_parser_perf_test.dart`](../test/data/subtitle/subtitle_markup_parser_perf_test.dart) | Subtitle markup plain-text fast path and rich parse bench (`MARKUP_BENCH_MODE`) |
| [`playback_session_persister_perf_test.dart`](../test/features/player/playback_session_persister_perf_test.dart) | `PlaybackSessionPersister` no-op snapshot dedupe, `transcriptId` preservation, and reset |
| [`yin_pitch_perf_test.dart`](../test/features/shadow_reading/yin_pitch_perf_test.dart) | FFT YIN pitch parity against naive YIN and 5s envelope timing |
| [`transcript_tile_perf_test.dart`](../test/features/transcript/transcript_tile_perf_test.dart) | Non-blur `TranscriptLineTile`, `TranscriptAlignedWords`, `TranscriptPanel` scoping, and 2k-line fling |
| [`worker_and_resample_perf_test.dart`](../packages/forced_alignment/test/worker_and_resample_perf_test.dart) | Pooled alignment worker reuse, eSpeak batch voice cache, and 30s resample bench |
| [`core_ui_perf_test.dart`](../test/core/theme/core_ui_perf_test.dart) | Resting `MediaCardTile` / `EnjoyPressable` / `Skeleton` / `EnjoyLogoMark` painter isolation and `buildLookupMarkdownStyleSheet` memo |
| [`craft_day_header_grouping_perf_test.dart`](../test/features/craft/presentation/craft_day_header_grouping_perf_test.dart) | `CraftDayGroupedFeed` memoized day headers and local-day counting (`CRAFT_DAY_BENCH_MODE`) |
| [`hotkey_dispatch_perf_test.dart`](../test/features/hotkeys/application/hotkey_dispatch_perf_test.dart) | Key-indexed hotkey dispatch parity, revision invalidation, and 10k-event A/B bench (`HOTKEY_DISPATCH_BENCH_MODE`) |
| [`lookup_l1_fast_path_perf_test.dart`](../test/features/lookup/presentation/lookup_l1_fast_path_perf_test.dart) | Lookup synchronous L1 peek fast path, credits-banner isolation, and L1 vs L2 bench (`LOOKUP_L1_BENCH_MODE`) |
| [`update_io_batch_perf_test.dart`](../test/features/update/application/update_io_batch_perf_test.dart) | Atomic snooze `writeSettings` transaction and sequential vs batched bench (`UPDATE_IO_BENCH_MODE`) |
