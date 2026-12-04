# Optimization backlog (updated 2026-12-04)

## Ready-to-ship (validated on main)
- (none in tree — 2026-12-04 draft on perf-assist/per-call-construction awaits review)

## Shipped as draft, awaiting review
- 2026-12-04: per-call-construction bundle (branch perf-assist/per-call-construction): normalizeWord top-level RegExp hoist; NetworkProxySettings.build one batched readSettings query (2 serial SELECTs → 1, counting spy DAO pins 1 query/0 getValue); position-tick wordPracticeSession family-member hoist (family call() constructs a FRESH descriptor per invocation — 2 descriptors + 2 existence listenables per tick → 0); loading-icon Paint cache in State (2 Paints + alpha Color → 0 per tick, pixel-identical rasterization pin). Measured: proxy ~2.0-2.2x, tick ~1.15-1.4x, arc paint ~1.1-1.2x, normalize ~1.0-1.15x (last two honestly small; sinks 2700/2000/244184/1297730 parity). Suite 7679/93.

## Merged (recent)
- 2026-12-03: line/track probe dedupe MERGED as PR #1570, commit 188c533b, 2026-12-03 05:32 UTC by an-lee (29th merged perf-improver PR).
- 2026-12-01: media-open probe dedupe MERGED as PR #1553, commit bcda50a5, 2026-12-02 01:58 UTC (28th).

## Remaining probe sites (user-action frequency, NOT per-open — bundle if a related surface is touched)
- MINOR: `autoTranslateSelectionId` (auto_translate_selection_providers.dart:43) probes directly; could watch the shared provider. Fires per picker build when signed-in.
- MINOR: practice_poster_builder.dart:109 probes per poster build (share-poster user action).
- MINOR: `_primaryTranscriptRowForMedia` probes per call (editor open, player interactions, auto-translate/enrichment controllers — user-action frequency).

## DISCUSSION-ITEM (unchanged)
- deeper watcher-sharing of `watchActiveTranscriptIds` (one subscription feeding id providers + lines) requires moving id providers off StreamProvider shapes (riverpod 3.5 generated stream providers have NO `.stream` modifier — verified in package source). All consumers verified AsyncValue-only, so a shape change is API-compatible, but `.distinct()`→record-structural-equality semantics shift = maintainer conversation first.

## Candidates (small; unverified since noted)
- 2026-11-23 sweep leftovers (NOT re-verified since): echoReferencePlainText per cue transition (LOW, card does not rebuild per tick); dock practised-count per cue tick (re-checked 2026-12-04: per cue transition over a small map — negligible); feed newest-publishedAt reduce.
- findSliverIndexByPrefixedId (sliver_key_index.dart) O(n) per alive child on grid re-emission — parked.
- RETIRED 2026-12-04: discover avatar strip List.contains — #1578 shows subscribedChannelIds is a Set today.

## Maintainer-decision items (re-verified present on main 2026-12-01)
- P7: auto-translate flush rebuilds 40–80 tiles + re-resolves secondary text per tile (flush machinery present in auto_translate_controller.dart).
- P8: position tracker + `position_buckets` both decide seek/bucket rule; 2× speed bucket crossing reads as a seek (both files present). NOTE 2026-12-04: the tracker file was touched by the per-call-construction draft (family-member hoist only — seek/bucket logic untouched).
- P10b: take timeline length from SQL revision projection instead of re-deriving (changes decode-memo keys).
- P3-reframed: `VocabularyReviewSessionLifecycle.start()` calls `repo.listAll()` and filters in Dart (vocabulary_review_session_lifecycle.dart:10).

## Context
- Twenty-nine perf-improver PRs merged (latest #1570 line/track probe dedupe, commit 188c533b, 2026-12-03 05:32 UTC). 2026-12-04 draft (per-call-construction bundle) awaits review — December issue #1554 references it by branch link; resolve the real PR number next run.
- 2026-12-04 sweep verdict: #1578 (library/selection/Discover consolidation) CLEAN — part-file split, shared SelectionControlInteraction primitive (same FocusableActionDetector shape), MediaCoreColumns column-dedup with unchanged indexes.
- 2026-12-01 verdict: #1541 Duet restyle + #1544/#1549–#1552 refactors swept CLEAN (71 lib files). 2026-11-28 survey verdicts still stand: startup path, lookup hot paths, sync drain/sort/queue, api client dispatch, youtube poll loop all CLEAN.
- Provider-cache/structural-pin method, decode-memo pattern, typed-data DSP rewrite, exact-scan pattern, stored-bytes passthrough, watched-SQL-aggregate, single-strip span pattern, shared-target-type-future threading, per-call-construction bundle all proven (see notes.md).
- Dead code noted: mispronouncedWordIndexes (word_note_indexes.dart) has no production callers; repository listDue has no production caller (DAO listDue kept as-is).
