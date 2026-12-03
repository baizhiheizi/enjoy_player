# Optimization backlog (updated 2026-12-03)

## Ready-to-ship (validated on main)
- (none in tree — 2026-12-03 draft on perf-assist/line-track-probe-dedupe awaits review)

## Shipped as draft, awaiting review
- 2026-12-01: media-open probe dedupe (branch perf-assist/media-open-probe-dedupe) MERGED as PR #1553, commit bcda50a5, 2026-12-02 01:58 UTC (28th merged perf-improver PR).
- 2026-12-03: line/track probe dedupe (branch perf-assist/line-track-probe-dedupe): watchPrimaryLines/watchSecondaryLines/watchTracks take optional `targetTypeFuture`; the three per-open watch surfaces (transcriptLinesForMediaProvider, secondaryTranscriptLinesForMediaProvider, allTranscriptsForMediaProvider) hand over the shared dexieTargetTypeForMediaProvider future — 3 independent probes (6 SELECTs) per open → 1 probe (2 SELECTs) shared. Measured ~1.25–1.55× per-open wall (direct-repo bench, sink 525 parity); resolutions==1 pin.

## Remaining probe sites (user-action frequency, NOT per-open — bundle if a related surface is touched)
- MINOR: `autoTranslateSelectionId` (auto_translate_selection_providers.dart:43) probes directly; could watch the shared provider. Fires per picker build when signed-in.
- MINOR: practice_poster_builder.dart:109 probes per poster build (share-poster user action).
- MINOR: `_primaryTranscriptRowForMedia` probes per call (editor open, player interactions, auto-translate/enrichment controllers — user-action frequency).

## DISCUSSION-ITEM (unchanged)
- deeper watcher-sharing of `watchActiveTranscriptIds` (one subscription feeding id providers + lines) requires moving id providers off StreamProvider shapes (riverpod 3.5 generated stream providers have NO `.stream` modifier — verified in package source). All consumers verified AsyncValue-only, so a shape change is API-compatible, but `.distinct()`→record-structural-equality semantics shift = maintainer conversation first.

## Candidates (remaining minors; not PR-worthy alone — bundle if a related surface is touched)
- MINOR: NetworkProxySettings.build awaits readSetting twice serially (proxy_providers.dart:22-27) → one batched SettingsDao read; fires per cold start. (re-verified 2026-12-01)
- MINOR: player_position_tracker.dart:114-116 double wordPracticeSessionProvider lookup per engine position event — hoist provider object. (re-verified 2026-12-01)
- MINOR: `normalizeWord` builds RegExp(r'[^\p{L}\p{N}\s]', unicode) per call (vocabulary_normalize.dart:6-9); call sites are word-tap/save frequency — trivial hoist. (re-verified 2026-12-01)
- LOW: loading_icon.dart:77-88,115-125 constructs two Paint objects per animation tick (18–24px, 1–2 instances during loading) — found in #1541 sweep 2026-12-01.
- NEGLIGIBLE: redundant parseYoutubeVideoId passes in youtubePlaybackVideoId; auto_translate_line_queue ListQueue.contains/remove O(n) viewport-bounded; prefs normalization sequential writes; SHA-256 fingerprint per lookup section.

## Minor (older sweep leftovers)
- 2026-11-23 sweep leftovers (unchanged): echoReferencePlainText per cue transition (LOW, card does not rebuild per tick); dock practised-count per cue tick; discover avatar strip List.contains; newest-publishedAt reduce.
- findSliverIndexByPrefixedId (sliver_key_index.dart) O(n) per alive child on grid re-emission — parked.

## Maintainer-decision items (re-verified present on main 2026-12-01)
- P7: auto-translate flush rebuilds 40–80 tiles + re-resolves secondary text per tile (flush machinery present in auto_translate_controller.dart).
- P8: position tracker + `position_buckets` both decide seek/bucket rule; 2× speed bucket crossing reads as a seek (both files present).
- P10b: take timeline length from SQL revision projection instead of re-deriving (changes decode-memo keys).
- P3-reframed: `VocabularyReviewSessionLifecycle.start()` calls `repo.listAll()` and filters in Dart (vocabulary_review_session_lifecycle.dart:10).

## Context
- Twenty-eight perf-improver PRs merged (latest #1553 media-open probe dedupe, commit bcda50a5, merged 2026-12-02 01:58 UTC). 2026-12-03 draft (line/track probe dedupe) awaits review — December issue #1554 references it by branch link; resolve the real PR number next run.
- 2026-12-01 verdict: #1541 Duet restyle + #1544/#1549–#1552 refactors swept CLEAN (71 lib files) — zero added RegExp/intl/blur/per-tick-allocation defects; hoisting discipline throughout.
- 2026-11-28 survey verdicts still stand: startup path, lookup hot paths, sync drain/sort/queue, api client dispatch, youtube poll loop all CLEAN.
- Provider-cache/structural-pin method, decode-memo pattern, typed-data DSP rewrite, exact-scan pattern, stored-bytes passthrough, watched-SQL-aggregate, single-strip span pattern, shared-target-type-future threading all proven (see notes.md).
- Dead code noted: mispronouncedWordIndexes (word_note_indexes.dart) has no production callers; repository listDue has no production caller (DAO listDue kept as-is).
