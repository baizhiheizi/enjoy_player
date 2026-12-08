# Performance measurement guide

How this project proves performance-sensitive behavior in CI. The companion
[testing.md](testing.md) covers commands, layout, and the coverage gate; this
guide is about **what to measure and how** when a change touches a user-visible
hot path (playback, startup, scrolling, transcript rendering, sync, media
import — see [architecture.md § Main-isolate performance](architecture.md#main-isolate-performance-windows)).

## Philosophy: structural tests over wall-clock benchmarks

Wall-clock timings in CI are noisy: shared runners, cold caches, and OS
schedulers turn micro-regressions into coin flips. This repo therefore prefers
**structural, deterministic assertions** that proxy for performance:

- Count **stream emissions** instead of timing rebuilds.
- Count **method entries** with a barrier-controlled double instead of racing
  concurrent calls.
- Scroll a **10k-item list** and assert zero exceptions instead of measuring
  frame times.
- Pin **`==` / `hashCode`** so `.distinct()` chains keep deduping.

Reserve wall-clock measurement for local investigation (DevTools CPU profiler
on the UI thread — see the architecture doc) and for the occasional
microbenchmark that cannot be expressed structurally (template below).

## Pattern 1: Value equality regression

Every `.distinct()` / dedupe chain is only as good as the domain type's
`==` / `hashCode`. Pin them field-by-field so a new field can't silently break
deduplication.

Real example — [`test/features/discover/discover_dedupe_test.dart`](../test/features/discover/discover_dedupe_test.dart)
(`Discover domain value equality` group):

```dart
final a = FeedEntry(videoId: 'v1', channelId: 'c1', title: 'Title', /* … */);
final b = FeedEntry(videoId: 'v1', channelId: 'c1', title: 'Title', /* … */);
final renamed = /* same but title differs */;

expect(a, equals(b));
expect(a.hashCode, equals(b.hashCode));
expect(a, isNot(equals(renamed)));
```

Apply to: any domain model flowing through a `.distinct()` stream or a
set/map keyed dedupe (Freezed generates these; the test guards the contract).

## Pattern 2: Stream emission counting

Drift watch streams re-emit on **any** write to the table. The repository
layer dedupes semantically-identical lists; prove it by counting emissions,
not by timing UI updates.

Real example — same file, `DiscoverRepository watch dedupe` group:

```dart
final emissions = <List<DiscoverChannel>>[];
final sub = repo.watchSubscriptions().listen(emissions.add);

await Future<void>.delayed(const Duration(milliseconds: 50));
final baseline = emissions.length;

await db.youtubeChannelSubscriptionDao.touchLastFetched(channelId, /* … */);
await Future<void>.delayed(const Duration(milliseconds: 50));
expect(emissions.length, lessThanOrEqualTo(baseline + 2)); // no unbounded growth

// …and the companion test: a REAL field change must still re-emit
await db.youtubeChannelSubscriptionDao.updateDisplayName(channelId, 'TED Talks');
expect(emissions.length, greaterThan(baseline));
```

Rules of thumb:

- Collect into a list with `listen(emissions.add)`; assert on `length` and on
  the **last** emission's contents.
- Always pair "dedupes when nothing changed" with "still emits when something
  changed" — a dedupe that never emits is a bug, not a win.
- Use `NativeDatabase.memory()` for isolation and speed.

## Pattern 3: Completer-barrier test double (single-flight)

To prove concurrent callers share one in-flight operation, stall the
operation with a `Completer` and count entries/completions.

Real example — [`test/features/discover/discover_refresh_single_flight_test.dart`](../test/features/discover/discover_refresh_single_flight_test.dart):

```dart
class _TestDiscoverRepository extends DiscoverRepository {
  _TestDiscoverRepository(super.db);
  Completer<void> barrier = Completer<void>();
  int refreshCallCount = 0;
  int refreshCompleteCount = 0;

  @override
  Future<DiscoverRefreshResult> refreshFeeds({bool force = false}) async {
    refreshCallCount++;
    await barrier.future;          // stall until the test releases us
    refreshCompleteCount++;
    return const DiscoverRefreshResult(/* … */);
  }
}

final first = notifier.refresh();
await Future<void>.delayed(Duration.zero);   // let the first call enter
final second = notifier.refresh();           // while first is in-flight

expect(repo.refreshCallCount, 1);            // deduped to one entry
repo.barrier.complete();
expect(await first, same(await second));     // identical result object
expect(repo.refreshCompleteCount, 1);
```

Also assert the **next** call after completion starts normally (the guard must
reset) — see the second test in that file.

## Pattern 4: Large-list widget stress

For scroll performance, build the worst realistic list, fling it, and assert
the tree survives with the expected per-tile behavior.

Real example — [`test/features/transcript/transcript_blur_long_list_perf_test.dart`](../test/features/transcript/transcript_blur_long_list_perf_test.dart):

```dart
const lineCount = 10000;
final lines = List.generate(lineCount, (i) => TranscriptLine(/* … */));

await tester.pumpWidget(/* MaterialApp + ListView.builder of TranscriptLineTile */);
await tester.pumpAndSettle();

expect(firstVisibleBlurWidget.revealed, isFalse);          // structural check
await tester.fling(find.byType(ListView), const Offset(0, -4000), 8000);
await tester.pumpAndSettle();
expect(tester.takeException(), isNull);                    // no overflow/dispose
```

`tester.takeException()` is the load-bearing assertion: layout overflows,
disposed-listener errors, and unbounded-constraint crashes all surface here
deterministically.

## Per-layer guidance

| Layer | What to assert | Reference |
|-------|----------------|-----------|
| Drift DAO streams | emission counts after no-op vs real writes | Pattern 2 |
| Domain models | `==` / `hashCode` field coverage | Pattern 1 |
| Riverpod notifiers | single-flight entry/completion counts, guard reset | Pattern 3 |
| Widget lists | 10k-item build + fling + `takeException()` | Pattern 4 |
| Main isolate | keep heavy work off the UI thread; profile locally with DevTools | [architecture.md](architecture.md#main-isolate-performance-windows) |

## Microbenchmark template (local only)

When a structural proxy is impossible (e.g. parse throughput), use this
zero-dependency harness locally. Do **not** gate CI on its wall-clock numbers.

```dart
test('parse 5k-line SRT (informational)', () {
  final parser = SrtParser(); // lib/data/subtitle/subtitle_parser.dart
  final input = /* build worst-case input */;

  // Warmup (JIT / caches).
  parser.parse(input);

  final sw = Stopwatch()..start();
  const runs = 20;
  for (var i = 0; i < runs; i++) {
    parser.parse(input);
  }
  sw.stop();

  // Assert a loose ceiling only (e.g. 10x the observed median) so the test
  // fails on order-of-magnitude regressions, not runner noise.
  final medianMs = sw.elapsedMilliseconds / runs;
  // ignore: avoid_print
  print('median: ${medianMs.toStringAsFixed(2)} ms/run');
  expect(medianMs, lessThan(500));
});
```

Keep the assertion **loose** (order-of-magnitude) and the input
**deterministic** (generated, not fixture-clock dependent).

## CI recommendations

- Structural tests (Patterns 1-4) run in the normal `flutter test` suite and
  count toward the coverage gate — see [testing.md](testing.md).
- A dedicated `test/perf/` directory and a benchmark smoke job are deferred
  future work; until then, keep perf tests in their feature's test folder next
  to the behavior tests.
- PRs touching a hot path must name the structural test (or manual DevTools
  evidence) that covers it — this is a constitution gate, not a convention.

## References

- [`test/features/discover/discover_dedupe_test.dart`](../test/features/discover/discover_dedupe_test.dart) — value equality + stream dedupe
- [`test/features/discover/discover_refresh_single_flight_test.dart`](../test/features/discover/discover_refresh_single_flight_test.dart) — single-flight barrier double
- [`test/features/transcript/transcript_blur_long_list_perf_test.dart`](../test/features/transcript/transcript_blur_long_list_perf_test.dart) — 10k-line scroll stress
- [`test/data/subtitle/subtitle_parser_perf_test.dart`](../test/data/subtitle/subtitle_parser_perf_test.dart) — SRT parse throughput: 5000-cue scale fixture, line-ending equivalence, local-only microbenchmark
- [`test/data/subtitle/ipa_mapping_perf_test.dart`](../test/data/subtitle/ipa_mapping_perf_test.dart) — familiar-form IPA derivation: 120 captured golden vectors, stress-mark and longest-match semantics, 2400-word scale fixture, local-only microbenchmark
- [`test/data/subtitle/transcript_word_ipa_perf_test.dart`](../test/data/subtitle/transcript_word_ipa_perf_test.dart) — familiar-form IPA memoization: visible-window rebuild and transcript readiness scan, local-only microbenchmarks
- [`test/features/transcript/transcript_timeline_character_count_test.dart`](../test/features/transcript/transcript_timeline_character_count_test.dart), [`test/features/transcript/transcript_timeline_character_count_perf_test.dart`](../test/features/transcript/transcript_timeline_character_count_perf_test.dart) — timeline revision character count: differential equivalence against the rune count, 20000-cue scale fixture, local-only microbenchmark
- [`test/features/transcript/transcript_recording_counts_perf_test.dart`](../test/features/transcript/transcript_recording_counts_perf_test.dart) — recording overlap counts: differential equivalence against the nested scan, degenerate-window semantics, two-scale local-only microbenchmark
- [`test/features/transcript/transcript_plain_cue_text_perf_test.dart`](../test/features/transcript/transcript_plain_cue_text_perf_test.dart) — plain cue text derivation: derivation-count per tile build, differential equivalence against the pre-fast-path parser (markup corpus + fuzz), visible-window/scroll microbenchmark
- [`test/features/transcript/auto_translate_source_key_perf_test.dart`](../test/features/transcript/auto_translate_source_key_perf_test.dart) — auto-translate source-key derivation: legacy-vs-memoized visible-window rebuild and long-transcript sweep, local-only microbenchmarks
- [`test/features/transcript/transcript_echo_region_card_rebuild_perf_test.dart`](../test/features/transcript/transcript_echo_region_card_rebuild_perf_test.dart) — echo-region card tile reuse: per-interaction tile-build counts (cue change, unchanged rebuild, recording-count change, range change, transcript-list invalidation), legacy-vs-cached long-block cue-change microbenchmark
- [`test/features/transcript/transcript_cue_id_perf_test.dart`](../test/features/transcript/transcript_cue_id_perf_test.dart) — cue identity (`cueIdFor`): derivation-count per line instance, differential equivalence against the unmemoized derivation over a marked-up corpus (including the empty-text sentinel), warm-window/fresh-line-sweep local-only microbenchmarks
- [`test/features/shadow_reading/pitch_contour_runs_perf_test.dart`](../test/features/shadow_reading/pitch_contour_runs_perf_test.dart) — pitch-contour voiced runs (`pitchContourRuns`): derivation-count per series per points identity (including the visibility toggle-on path), differential equivalence against the unmemoized derivation over a dropout/octave-error corpus, playback-loop/fresh-series-sweep local-only microbenchmarks
- [`test/features/asr/domain/asr_timeline_builder_perf_test.dart`](../test/features/asr/domain/asr_timeline_builder_perf_test.dart) — ASR timeline build (`buildAsrTranscriptLines`): incremental line grouping — differential equivalence against the legacy join-per-step derivation over a curated boundary corpus (separator arithmetic, gap/duration boundaries, astral chars, empty segments) × parameter variants plus a seeded fuzz corpus, and word-path/segment-path/plain-text local-only microbenchmarks
- [`test/features/lookup/presentation/lookup_credits_reporting_test.dart`](../test/features/lookup/presentation/lookup_credits_reporting_test.dart) — lookup credits-summary refresh: fetch-count per result/error token (first token, identical re-emissions flat, fresh token, per-section independence, untokened banner schedules unconditional)
- [`test/core/presentation/relative_day_label_perf_test.dart`](../test/core/presentation/relative_day_label_perf_test.dart) — the shared `cachedDateFormat` cache (`relativeDayLabel` short-date branch, craft history tile subtitle): differential equivalence against fresh per-row constructions across en/de/ja, per-locale cache-key distinctness, fresh-vs-cached local-only microbenchmarks
- [`test/core/format/cached_date_format_test.dart`](../test/core/format/cached_date_format_test.dart) — the shared `cachedDateFormat` helper: instance identity per pattern+locale, locale canonicalization (`zh-CN` ≡ `zh_CN`), byte-identical output against every replaced constructor shape (single skeleton and composed) across en/zh_CN/de/ja, per-locale output distinctness, default-locale fallback
- [`test/core/format/cached_number_format_test.dart`](../test/core/format/cached_number_format_test.dart) — the shared `cachedNumberFormat` / `cachedDecimalPattern` / `cachedSimpleCurrency` caches: instance identity per pattern+locale and per locale+currency-name key, locale canonicalization (`zh-CN` ≡ `zh_CN`), currency-name distinctness (locale default vs explicit code vs empty code), decimal-digit count distinctness, byte-identical output against fresh constructions
- [`test/core/presentation/date_format_caches_shapes_test.dart`](../test/core/presentation/date_format_caches_shapes_test.dart) — the shared `cachedDateFormat` / `cachedDecimalPattern` caches in the credits usage table/cards, sync last-sync stamp, and home date overline: differential equivalence against fresh constructions across en/de/ja (DateFormat + NumberFormat shapes), repeated-call stability guarding the `addPattern` mutation trap, fresh-vs-cached local-only microbenchmarks
- [`test/features/subscription/presentation/widgets/subscription_status_card_perf_test.dart`](../test/features/subscription/presentation/widgets/subscription_status_card_perf_test.dart) — subscription status card formatters (shared `cachedDateFormat` `yMMMMd` membership date, credits `cachedDecimalPattern`): differential equivalence against fresh constructions across en/de/ja, per-locale distinctness, repeated-call stability, fresh-vs-cached per-call and per-card-build local-only microbenchmarks
- [`test/features/subscription/presentation/widgets/balance_to_credits_perf_test.dart`](../test/features/subscription/presentation/widgets/balance_to_credits_perf_test.dart) — the legacy-balance card's currency label (`cachedSimpleCurrency`): differential equivalence against fresh `NumberFormat.simpleCurrency` constructions across en/de/ja, per-locale key distinctness, repeated-call stability, fresh-vs-cached per-call and per-card-build local-only microbenchmarks
- [`test/features/transcript/transcript_lines_provider_dedupe_test.dart`](../test/features/transcript/transcript_lines_provider_dedupe_test.dart), [`test/features/transcript/transcript_tracks_dedupe_test.dart`](../test/features/transcript/transcript_tracks_dedupe_test.dart), [`test/data/db/recording_dao_dedupe_test.dart`](../test/data/db/recording_dao_dedupe_test.dart) — more emission-counting coverage
- [`test/features/player/presentation/root_shell_overlay_scope_test.dart`](../test/features/player/presentation/root_shell_overlay_scope_test.dart), [`test/features/player/presentation/widgets/player_surface_overlay_churn_test.dart`](../test/features/player/presentation/widgets/player_surface_overlay_churn_test.dart), [`test/features/player/presentation/widgets/youtube_video_stage_scope_test.dart`](../test/features/player/presentation/widgets/youtube_video_stage_scope_test.dart) — widget-instance identity as a rebuild counter (overlay open/close, registry churn, buffering flips)
- [`test/features/player/presentation/widgets/sentence_ruler_test.dart`](../test/features/player/presentation/widgets/sentence_ruler_test.dart) — the scrubber's elapsed label follows position ticks without per-tick churn, and the ruler paints a static track layer plus a playhead layer
- [`test/features/vocabulary/vocabulary_explanation_decode_perf_test.dart`](../test/features/vocabulary/vocabulary_explanation_decode_perf_test.dart) — vocabulary explanation decodes and contextual markdown parse: derivation-count per blob (repeat calls share the instance, content-keyed, LRU eviction at capacity 8, failed decodes re-run), differential equivalence against fresh decodes over a seeded fuzz corpus, fresh-vs-cached local-only microbenchmarks
- [`test/core/utils/remote_thumbnail_url_perf_test.dart`](../test/core/utils/remote_thumbnail_url_perf_test.dart) — card-artwork URL derivation (`remoteThumbnailForCard`): content-keyed memos (path-only store for the one-argument card calls, tuple-keyed store for sourced calls) — derivation-count pins (once per content, copy-key hits, tuple-key distinctness, cached null results, null/empty parity, LRU eviction), differential equivalence against the unmemoized derivation over curated edges plus a seeded fuzz corpus, rebuild-pass/512-distinct-sweep local-only microbenchmarks
- [`test/features/craft/domain/craft_text_gate_perf_test.dart`](../test/features/craft/domain/craft_text_gate_perf_test.dart) — Craft per-rebuild text gates (`meetsCraftMinTextLength`, `collapsedLength`, `CraftJobState.isRawTranscriptDirty`): scan-based equivalents of the collapse+trim composition — exhaustive per-code-unit differential sweep of the BMP in interior/leading/trailing/alone positions, astral and unpaired-surrogate samples, seeded fuzz over the full whitespace-class alphabet, exact 9/10/11 boundary pins, dirty-getter pin set (equal strings, whitespace-only difference, same-length-different-content, length difference), typing-state/mid-text/5000-char gate and edited-pair dirty-getter local-only microbenchmarks
- [`test/features/craft/domain/craft_entry_decode_memo_test.dart`](../test/features/craft/domain/craft_entry_decode_memo_test.dart) — the craft entries stream decode (`decodeCraftHighlightsJson`/`decodeCraftAudioVariantsJson`/`decodeCraftContextRefJson` through `CraftEntryModel.fromRow`): content-keyed `L1Store` memos (capacity 128) so unchanged rows share decoded instances across emissions — identical-instance pins per payload type, fresh-decode oracle equivalence, malformed derive-once pins, LRU eviction re-derivation, fromRow field-equality and shared-instance pins, empty-raw const shortcuts
- [`test/features/craft/domain/craft_rebuild_perf_test.dart`](../test/features/craft/domain/craft_rebuild_perf_test.dart) — the craft rebuild/decode benches: 60-row fromRow emission A/B (`CRAFT_FROMROW_BENCH_MODE=legacy|memo`) and the mini-echo annotated-token classify A/B (`CRAFT_TOKENIZE_BENCH_MODE=legacy|hoisted`, per-call vs top-level `RegExp`), one implementation per fresh process with sink parity between arms
- [`test/features/vocabulary/vocabulary_due_preview_perf_test.dart`](../test/features/vocabulary/vocabulary_due_preview_perf_test.dart) — the Review-tab due preview (`buildVocabularyDuePreview`, `vocabularyDuePreviewProvider`): single-pass due count + first-words equivalence against the due-mode session queue (boundary pins on the due predicate, truncation/overflow, seeded fuzz corpora), per-emission recompute / between-emission cache pins, legacy-vs-preview local-only microbenchmarks
- [`test/features/vocabulary/vocabulary_review_options_perf_test.dart`](../test/features/vocabulary/vocabulary_review_options_perf_test.dart) — the Review-tab custom-review panel counts (due/all tiles read `vocabularyDuePreviewProvider`/`items.length`, languages read `vocabularyListLanguagesProvider` instead of per-rebuild queue builds + set derivation): differential equivalence against the session-queue derivations (due boundary, seeded fuzz corpora), per-emission recompute / between-emission cache pins for the languages provider, legacy-vs-provider-read local-only microbenchmarks
- [`test/features/shadow_reading/pronunciation_score_parse_perf_test.dart`](../test/features/shadow_reading/pronunciation_score_parse_perf_test.dart) — the take-row pronunciation-score fallback (`pronunciationScoreFromRecording`): content-keyed `L1Store` memo for the `jsonDecode`-based `PronScore` extraction — derivation-count pins (once per raw string, copy-key hits, column short-circuit, cached null parses, LRU eviction at capacity 128), differential equivalence against the fresh decode over curated edges plus a seeded fuzz corpus, held-instance/copy-key panel-pass local-only microbenchmarks (both regimes run the legacy and memoized arms through the same harness; the copy-key regime rebuilds each row with a fresh `assessmentJson` string per pass, matching the per-emission Drift row materialization, where a memo hit costs O(len) hashing plus equality rather than a bare map lookup)
- [`packages/forced_alignment/test/mfcc_extractor_test.dart`](../packages/forced_alignment/test/mfcc_extractor_test.dart) — the forced-alignment MFCC extractor (`extractMfccFrames`): in-package typed-data pipeline (iterative radix-2 FFT plan, sparse mel filterbank, precomputed DCT-II cos table) replacing the boxed `mcfcc_nsn` per-frame composition — differential equivalence against the `mcfcc_nsn` oracle (tonal/noisy/formant/dc/near-silent corpora × amplitudes, below/at/past-window edge lengths), padded-short-signal pin, hop-arithmetic frame-count pins, oracle-vs-extractor DTW map-equality pin, fresh-vs-rerun determinism
- [`packages/forced_alignment/test/mfcc_extractor_perf_test.dart`](../packages/forced_alignment/test/mfcc_extractor_perf_test.dart) — legacy boxed vs typed-data extractor on 5 s / 30 s corpora, sampler-strip sink parity between arms, local-only microbenchmarks
- [`test/core/presentation/language_code_label_perf_test.dart`](../test/core/presentation/language_code_label_perf_test.dart) — the compact-chip language code label (`languageCodeLabel`): allocation-free first-separator scan replacing the per-call `RegExp('[-_]')` split — curated edges, exhaustive BMP sweep in interior/leading/trailing/alone positions, astral and unpaired-surrogate samples, seeded fuzz, label pins, 502-tag legacy-vs-scan local-only microbenchmarks
- [`test/features/player/presentation/widgets/format_rate_core_perf_test.dart`](../test/features/player/presentation/widgets/format_rate_core_perf_test.dart) — the dock rate label (`formatRateCore`): trailing-zero strip scan replacing the per-call lookbehind `RegExp` replace — dock rates, rounding/string-shape edges, six-regime seeded fuzz, rate pins, 502-call legacy-vs-scan local-only microbenchmarks
- [`test/features/sync/domain/youtube_upload_retry_payload_perf_test.dart`](../test/features/sync/domain/youtube_upload_retry_payload_perf_test.dart) — the `SyncYoutubeUploadRetry.processRetry` race-guard payload (stored row snapshot handed through instead of a per-attempt `encode()` re-encode of the embedded timeline): seeded-fuzz decode→encode round-trip equivalence plus passthrough pins, legacy encode-derived vs stored-passthrough local-only microbenchmarks at ~100 KB and ~1 MB timeline corpora with sink parity between arms
- [`test/data/db/daos/vocabulary_item_dao_test.dart`](../test/data/db/daos/vocabulary_item_dao_test.dart), [`test/data/db/daos/vocabulary_item_dao_perf_test.dart`](../test/data/db/daos/vocabulary_item_dao_perf_test.dart) — the sidebar due-badge source (`VocabularyItemDao.watchDueCount`): watched SQL `COUNT(*)` aggregate (SQLite `strftime` epoch seconds against drift's integer-second DateTime storage, re-evaluated per table update) replacing the full-table Dart scan — differential pins against the Dart predicate on whole-second boundary and sub-second truncation corpora, clock-freshness pin (a write after the schedule crosses re-emits the new count), reschedule/delete emission sequence, legacy fetch-and-count vs aggregate local-only microbenchmarks at 500/5000 rows with sink parity between arms
- [`test/features/lookup/application/vocabulary_context_builder_perf_test.dart`](../test/features/lookup/application/vocabulary_context_builder_perf_test.dart) — the lookup-open context span (`resolveVocabularyContextSpan`, mapped by `mediaVocabularyContextFromSpan`): single-strip window resolution (plain cue text derived once per line, reused for the join, offsets, and final text) and a single shared span per open instead of one per builder — record-level differential against the legacy derivation over echo/punctuation/seed-edge scenarios plus seeded en/zh fuzz corpora, open-pair sink parity (double resolution vs single), and resolver / open-pair local-only microbenchmarks
- [`test/features/transcript/media_open_target_type_probe_perf_test.dart`](../test/features/transcript/media_open_target_type_probe_perf_test.dart) — the per-open target-type probes (`activeTranscriptIdProvider`, `secondaryTranscriptIdProvider`, `transcriptHasLinesForMediaProvider`): one shared `dexieTargetTypeForMediaProvider` resolution instead of one probe pair per provider — single-resolution pin across the three parents, absent-media projections, live echo-session/transcript re-emission with per-projection distinct semantics, shared-vs-per-parent local-only microbenchmark with projection sink parity between arms
- [`test/features/transcript/media_open_line_track_probe_perf_test.dart`](../test/features/transcript/media_open_line_track_probe_perf_test.dart) — the per-open line/track watches (`transcriptLinesForMediaProvider`, `secondaryTranscriptLinesForMediaProvider`, `allTranscriptsForMediaProvider`): the repository watch methods take the shared `dexieTargetTypeForMediaProvider` future (`targetTypeFuture`) instead of probing per watch — single-resolution pin across the three surfaces, absent-media projections, live primary-reassignment / track-landing re-emissions, shared-vs-per-watch local-only microbenchmark with emission sink parity between arms
- [`test/features/vocabulary/vocabulary_normalize_perf_test.dart`](../test/features/vocabulary/vocabulary_normalize_perf_test.dart) — `normalizeWord`: hoisted top-level `RegExp` instead of a per-call construction — curated edges plus seeded fuzz equivalence against a per-call-regex legacy replica, 502-word legacy-vs-hoisted local-only microbenchmark with sink parity between arms
- [`test/core/presentation/loading_icon_perf_test.dart`](../test/core/presentation/loading_icon_perf_test.dart) — the arc spinner (`LoadingIcon`): painter-delegate-owned `Paint`s rebuilt only on color/stroke-width changes instead of two fresh `Paint`s per paint — pixel-identical rasterization pin (determinate + indeterminate arcs) against a per-paint legacy replica, 502-paint legacy-vs-cached local-only microbenchmark with sink parity between arms
- [`test/core/network/proxy/network_proxy_settings_perf_test.dart`](../test/core/network/proxy/network_proxy_settings_perf_test.dart) — the proxy settings provider (`NetworkProxySettings.build`): one batched `SettingsDao.readSettings` query instead of two serial `readSetting` round-trips per cold start — defaults / stored-value / save round-trip pins with a counting spy DAO pinning one batched query and zero `getValue` calls, serial-vs-batched local-only microbenchmark with sink parity between arms
- [`test/features/player/application/player_position_tracker_perf_test.dart`](../test/features/player/application/player_position_tracker_perf_test.dart) — the position-tick provider read (`PlayerPositionTracker`): the `wordPracticeSessionProvider(mediaId)` family member hoisted once per subscription instead of two family constructions per tick — looping-state tick bench (legacy per-tick family calls vs hoisted descriptor) with tick sink parity between arms
- [`test/data/db/daos/settings_dao_test.dart`](../test/data/db/daos/settings_dao_test.dart) — the cold-start settings normalization write (`SettingsDao.writeSettings`): one batched multi-key write instead of one `writeSetting` round trip per key — insert-count pin (zero per-key `runInsert` calls), overwrite and empty-map no-op pins, plus the `AppPreferencesCtrl` fresh-database build persisting all three canonicalized keys
- [testing.md](testing.md) — commands, layout, coverage gate
- [architecture.md § Main-isolate performance](architecture.md#main-isolate-performance-windows) — profiling guidance
