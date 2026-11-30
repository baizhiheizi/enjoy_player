# Optimization backlog (updated 2026-11-30)

## Ready-to-ship (validated on main)
- (none in tree — 2026-11-30 draft on perf-assist/lookup-span-single-resolve awaits review)

## Shipped as draft, awaiting review
- MEDIUM: duplicate `resolveVocabularyContextSpan` per lookup open + plainCueText 2-3x re-strips → ADDRESSED 2026-11-30 by draft PR (branch perf-assist/lookup-span-single-resolve, commit 15e88e71): one shared span per open, strip-once window list, mediaVocabularyContextFromSpan mapping, dead wrappers deleted. Measured ~1.9x resolver, ~3.9x per open (~34 → ~9 µs on a 300-line transcript).

## Candidates (remaining minors; not PR-worthy alone — bundle if a related surface is touched)
- MINOR: `normalizeWord` builds RegExp(r'[^\p{L}\p{N}\s]', unicode) per call (vocabulary_normalize.dart:6-9); call sites vocabulary_repository.dart:327,426 + add_to_vocabulary_control.dart:62 — trivial hoist to top-level final.
- MINOR: NetworkProxySettings.build awaits readSetting twice serially (proxy_providers.dart:22-27) → one batched SettingsDao.readSettings; fires per cold start.
- MINOR: player_position_tracker.dart:114-116 reads wordPracticeSessionProvider.exists twice per engine position event — hoist local.
- MINOR: active_transcript_provider.dart:12-33 — activeTranscriptId + secondaryTranscriptId each run dexieTargetTypeForId DB read + subscribe same stream, per media open (the CALL-SITE double read in transcript_lookup_open.dart was removed 2026-11-30 by the lookup-span draft; the provider-internal dual stream remains).
- NEGLIGIBLE: redundant parseYoutubeVideoId passes in youtubePlaybackVideoId (youtube_video_identity.dart:108-110, callers per media open — I/O dominated); auto_translate_line_queue ListQueue.contains/remove O(n) but viewport-bounded; prefs normalization sequential writes (rare); SHA-256 fingerprint per lookup section.

## Minor (older sweep leftovers)
- 2026-11-23 sweep leftovers (unchanged): echoReferencePlainText per cue transition (LOW, card does not rebuild per tick); dock practised-count per cue tick; discover avatar strip List.contains; newest-publishedAt reduce.
- findSliverIndexByPrefixedId (sliver_key_index.dart) O(n) per alive child on grid re-emission — parked.

## Maintainer-decision items (re-verified present on main 2026-11-30)
- P7: auto-translate flush rebuilds 40–80 tiles + re-resolves secondary text per tile.
- P8: position tracker + `position_buckets` both decide seek/bucket rule; 2× speed bucket crossing reads as a seek.
- P10b: take timeline length from SQL revision projection instead of re-deriving (changes decode-memo keys).
- P3-reframed: `VocabularyReviewSessionLifecycle.start()` still calls `repo.listAll()` and filters in Dart (vocabulary_review_session_lifecycle.dart:10).

## Context
- Twenty-six perf-improver PRs merged (latest #1521 due-count SQL aggregate, merged 2026-11-30 00:59 UTC; maintainer follow-up #1523 tightened its bench to like-with-like arms + added one-shot dueCount()); 2026-11-30 draft (lookup span dedupe, perf-assist/lookup-span-single-resolve) awaits review — issue #1192 references it by branch link; resolve the real PR number next run (publishes ≥ #1537).
- 2026-11-28 survey verdicts: startup path CLEAN (main defers window/webview/espeak; themes cached; auth restore parallel); lookup hot paths CLEAN (binary search + Expando-memoized tables, timeline LRU, echo window memo); sync drain/sort/queue CLEAN; api client dispatch CLEAN (gated isolate encode/decode); youtube poll loop CLEAN (backoff + in-flight guards).
- Provider-cache sweep method + house decode-memo pattern (L1Store + _Hit wrapper + @visibleForTesting counter) proven; typed-data DSP rewrite pattern proven; exact-scan pattern proven; stored-bytes passthrough pattern proven 2026-11-28; watched-SQL-aggregate pattern proven 2026-11-29; single-strip + single-resolution span pattern proven 2026-11-30 (record-type differential vs legacy replica).
- Dead code noted: mispronouncedWordIndexes (word_note_indexes.dart) has no production callers; repository listDue has no production caller (DAO listDue kept as-is).
- Possible future DSP candidates if alignment grows: share one _MfccTables across ref+source extracts; plan-cache keyed by fftSize.
