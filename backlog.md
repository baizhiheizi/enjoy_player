# Optimization backlog (updated 2026-11-28)

## Ready-to-ship (validated on main)
- (none — 2026-11-28 shipped the youtube-upload retry payload passthrough; draft branch perf-assist/retry-payload-passthrough awaits review)

## New candidates (2026-11-28 sweep: startup/lookup/vocab-application + sync/data-layer/youtube-data)
- MEDIUM: duplicate `resolveVocabularyContextSpan` per lookup open (transcript_lookup_open.dart:55-82) — `buildVocabularyContext` + `buildMediaVocabularyContext` both resolve the identical span whenever mediaId+sourceType known (normal video/audio case); each resolution = active-cue binary search + sentence-boundary RegExp.allMatches over joined echo text + per-line plainCueText strips + sublist. Fix: resolve once, pass into both builders. Bundle with: plainCueText recomputed 2-3x per line WITHIN one resolution (vocabulary_context_builder.dart:138-165,264-273 — strip once into List<String>, reuse for join + offsets).
- MEDIUM: `watchDueCount` full-table Dart scan per vocabulary write (vocabulary_item_dao.dart:61-80) — Drift watch over ALL rows, Dart-side due count, watched app-wide by sidebar badge (app_sidebar.dart:321); fires per review answer/add/edit/delete/sync page upsert. Fix: SUM(CASE) watched aggregate via customSelect+watchSingle, house pattern = SyncQueueRepository.watchCounts (sync_queue_repository.dart:148-167). Bundle: listDue Dart-side predicate half (same file 43-56).
- MINOR: `normalizeWord` builds RegExp(r'[^\p{L}\p{N}\s]', unicode) per call (vocabulary_normalize.dart:6-9); call sites vocabulary_repository.dart:327,426 + add_to_vocabulary_control.dart:62 — trivial hoist to top-level final.
- MINOR: NetworkProxySettings.build awaits readSetting twice serially (proxy_providers.dart:22-27) → one batched SettingsDao.readSettings; fires per cold start, gates when proxy config reaches SystemProxyCoordinator.
- MINOR: player_position_tracker.dart:114-116 reads wordPracticeSessionProvider.exists twice per engine position event — hoist local.
- MINOR: active_transcript_provider.dart:12-33 — activeTranscriptId + secondaryTranscriptId each run dexieTargetTypeForId DB read + subscribe same stream, per media open.
- NEGLIGIBLE: redundant parseYoutubeVideoId passes in youtubePlaybackVideoId (youtube_video_identity.dart:108-110, callers per media open — I/O dominated); auto_translate_line_queue ListQueue.contains/remove O(n) but viewport-bounded; prefs normalization sequential writes (rare); SHA-256 fingerprint per lookup section.

## Minor (not PR-worthy alone; bundle candidates if a related surface is touched)
- 2026-11-23 sweep leftovers (unchanged): echoReferencePlainText per cue transition (LOW, card does not rebuild per tick); dock practised-count per cue tick; discover avatar strip List.contains; newest-publishedAt reduce.
- findSliverIndexByPrefixedId (sliver_key_index.dart) O(n) per alive child on grid re-emission — parked.

## Maintainer-decision items (re-verified present on main 2026-11-22)
- P7: auto-translate flush rebuilds 40–80 tiles + re-resolves secondary text per tile.
- P8: position tracker + `position_buckets` both decide seek/bucket rule; 2× speed bucket crossing reads as a seek.
- P10b: take timeline length from SQL revision projection instead of re-deriving (changes decode-memo keys).
- P3-reframed: `VocabularyReviewSessionLifecycle.start()` still calls `repo.listAll()` and filters in Dart (vocabulary_review_session_lifecycle.dart:10).

## Context
- Twenty-four perf-improver PRs merged (latest #1498 hot RegExp scans = commit c82e3a4a, merged 2026-11-27 23:33 UTC); 2026-11-28 draft (retry payload passthrough, perf-assist/retry-payload-passthrough) awaits review.
- 2026-11-28 survey verdicts: startup path CLEAN (main defers window/webview/espeak; themes cached; auth restore parallel); lookup hot paths CLEAN (binary search + Expando-memoized tables, timeline LRU, echo window memo); sync drain/sort/queue CLEAN; api client dispatch CLEAN (gated isolate encode/decode); youtube poll loop CLEAN (backoff + in-flight guards).
- Provider-cache sweep method + house decode-memo pattern (L1Store + _Hit wrapper + @visibleForTesting counter) proven; typed-data DSP rewrite pattern proven; exact-scan pattern proven; stored-bytes passthrough pattern (contract-pinned byte equality replacing a re-derivation) proven 2026-11-28.
- Dead code noted: mispronouncedWordIndexes (word_note_indexes.dart) has no production callers.
- Possible future DSP candidates if alignment grows: share one _MfccTables across ref+source extracts; plan-cache keyed by fftSize.
