# Optimization backlog (updated 2026-12-01)

## Ready-to-ship (validated on main)
- (none in tree — 2026-12-01 draft on perf-assist/media-open-probe-dedupe awaits review)

## Shipped as draft, awaiting review
- MEDIUM: 6 Dexie target-type SELECT probes per media open (2 per provider × activeTranscriptId + secondaryTranscriptId + transcriptHasLinesForMedia) → ADDRESSED 2026-12-01 by draft PR (branch perf-assist/media-open-probe-dedupe, commit 624c2a38): all three watch the shared dexieTargetTypeForMediaProvider future; 6 → 2 probes per open. Measured ~1.15–1.2× per-open wall on in-memory DB (container construction dominates; probe share −3×), projection sink parity 945.

## Follow-ups from the 2026-12-01 draft (needs care, NOT this PR)
- MEDIUM-ish: `TranscriptRepository.watchPrimaryLines`/`watchSecondaryLines` (transcript_repository_lines.dart:72) each still run their own probe pair + subscribe `watchActiveTranscriptIds` per open. Threading a pre-resolved `targetType` (precedent: resolve.dart:62 optional param) turns the provider builds ASYNC → consumer-visible loading timing change. Needs timing-risk review before shipping.
- DISCUSSION-ITEM: deeper watcher-sharing of `watchActiveTranscriptIds` (one subscription feeding id providers + lines) requires moving id providers off StreamProvider shapes (riverpod 3.5 generated stream providers have NO `.stream` modifier — verified in package source). All consumers verified AsyncValue-only (.value/.valueOrNull/listen/read), so a shape change is API-compatible, but `.distinct()`→record-structural-equality semantics shift = maintainer conversation first.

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
- Twenty-seven perf-improver PRs merged (latest #1537 lookup-span single-resolve, commit 2df1e3d7, merged 2026-11-30 22:36 UTC). 2026-12-01 draft (media-open probe dedupe) awaits review — December issue references it by branch link; resolve the real PR number next run (publishes ≥ #1553).
- 2026-12-01 verdict: #1541 Duet restyle + #1544/#1549–#1552 refactors swept CLEAN (71 lib files) — zero added RegExp/intl/blur/per-tick-allocation defects; hoisting discipline throughout.
- 2026-11-28 survey verdicts still stand: startup path, lookup hot paths, sync drain/sort/queue, api client dispatch, youtube poll loop all CLEAN.
- Provider-cache/structural-pin method, decode-memo pattern, typed-data DSP rewrite, exact-scan pattern, stored-bytes passthrough, watched-SQL-aggregate, single-strip span pattern all proven (see notes.md).
- Dead code noted: mispronouncedWordIndexes (word_note_indexes.dart) has no production callers; repository listDue has no production caller (DAO listDue kept as-is).
