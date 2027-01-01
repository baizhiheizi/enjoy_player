# Craft

`CraftAudioArbiter` stops competing playback before card audio, take preview or capture starts. Capture excludes both playback surfaces. Assessment blocks another Mini-Echo and assessment; playback remains available. Sentence seeks and focused playback continue the active or paused speed.

Craft listens to `accountSessionCtrlProvider` for resource cleanup. Async actions capture the account epoch and check it with the mounted state and owner before applying results.

## Craft 2.0 (Enjoy Cloud Native)

Legacy `/craft?from=player&mediaId=…` links redirect to `/player/:mediaId/craft` with their timing, line and quote before the screen opens. Missing or blank media IDs leave the ordinary Craft tab visible.

During Mini-Echo capture the input dock keeps typing and the text composer available while disabling the voice prompt microphone.

`/craft` (localized as **随口练** in Simplified Chinese) is a single-screen Duet workbench. Short text and voice requests stream rewrites and audio from **Enjoy Cloud**; they do not use the BYOK modality settings. The workbench stores entries in the per-user `craft_entries` table (introduced in schema v23).

- **Top bar and shell:** On compact mobile viewports, bottom-nav `/craft` keeps the `RootShell` bottom navigation bar visible and hides the back button when nothing is behind the route. Contextual player-launched Craft (`/player/:mediaId/craft`, including redirected legacy links with a valid `mediaId`) hides the mobile bottom navigation bar, stays inside the `/player/` stack so playback teardown does not fire, shows `CraftPlayerReturnBanner` with the borrowed subtitle line, and returns to the exact playback position and line on back/close. `CraftTopBar` renders a single compact header row (optional `<` back, title, persisted **IPA** phonetics toggle, and a unified language/voice sheet pill that formats compact mobile voice labels as `<shortName> · <region>` via `CraftVoiceSpec.compactLabel` while keeping the full label in tooltips, semantics, and desktop headers). On desktop (`>= breakpointRail`), `AppSidebar` remains visible and the header adds the **Echo today** pill.
- **Input:** Mobile defaults to a WeChat-style **Hold to talk** voice bar (`按住 说话`, slide up `> 56 px` to cancel, slide left `> 56 px` to lock hands-free, release to send) paired with a keyboard button that opens a balanced frameless text composer sheet (`CraftTextComposerSheet`) with a symmetric `Cancel | Title | Send` header, neutral placeholder copy, a horizontally scrollable inspiration chip strip, progressive disclosure for long-text routing and character counts (hidden when empty/short; subtle counter from 180 chars; compact animated notice when `isLong`), and a streamlined bottom toolbar combining concise **Paste** and inline voice dictation (capped at 3:00, transcribed via `/api/v1/ai/craft/prepare` without consuming TTS credits). Desktop offers a **Speak** button, an inline frameless quick-type field, an expand button for the composer sheet, and a persisted **Review before translating** toggle (`CraftPreferences.reviewBeforeCraft`). [`craft_request.dart`](../../lib/features/craft/domain/craft_request.dart) defines the text gate: at least two CJK, kana, or Hangul code points, or at least four non-whitespace code points. The mic records 16 kHz mono PCM16 WAV through the shared `MicCaptureSession` (with `pause()` / `resume()` support). Default voice limit is 3:00 (180 s), dynamically extended up to 10:00 (600 s) when `GET /api/v1/ai/craft/voices` returns `capabilities.max_voice_duration_seconds`.
- **Draft Review, Long Passages & Context Notes (schema v26):** Short text/voice inputs bypass confirmation by default for instant 1-step output; **Draft Review** opens automatically for long text (> 250 chars or > 3 sentences), voice takes > 45 s, server `long_text_handoff` SSE events, 3–10 min async ASR completions, or whenever **Review before translating** is enabled. `POST /api/v1/ai/craft/prepare` cleans spoken fillers/self-corrections in the original language and returns ambiguity hints and estimated credits. Inside the Draft Review modal/sheet (`CraftDraftReviewModal`), learners can edit the cleaned text (up to 10,000 chars), inspect/restore `rawSourceText`, add a `contextNote` (≤ 200 chars with quick tone/audience chips), and either **Confirm & Craft** (short) or **Translate & Save to Audio Library** / **Extract Key Cards (3–5)** (`POST /api/v1/ai/craft/long`). Card headers expose an inline Edit pencil button opening the upgraded edit-source dialog with `contextNote`, collapsible raw transcript preview, and the server-backed 5-minute first re-craft waiver badge (`reRewriteWaiverAvailable`).
- **3–10 Minute Async ASR (`CraftLongAudioService`):** Voice captures exceeding `capabilities.async_asr_threshold_seconds` (180 s) or `capabilities.max_sync_audio_bytes` (8 MiB) upload via `PUT /api/v1/ai/audio/media/:ref`, submit `POST /api/v1/ai/audio/transcriptions` with `source: 'craft'`, and poll with the shared `[2, 3, 5, 5, 8, 10]` second ladder (5-minute window, retrying transient transport/5xx/429 errors) before opening Draft Review. Failed uploads/polls retain the temp file and completed upload/job/transcript keys for idempotent **Retry upload** or **Discard** without re-recording.
- **Focus-aware cards and Duet practice bar:** Only the focused (or streaming/recording) card expands in full; unfocused historical cards render as compact 2-line peek rows with a soft-blue quick-play circle and expand on tap. Focused cards display the target expression in Literata with optional stacked per-word IPA labels (sourced from `alignmentJson` phones or Azure assessment phonemes via [`craft_entry_ipa.dart`](../../lib/features/craft/presentation/widgets/craft_entry_ipa.dart)), a compact `EnjoySegmentedControl` for natural/concise/formal rewrites, a Duet practice bar mirroring the Echo player (primary row with `Original` soft-blue circle, violet Shadow pill, and intrinsic-width quiet `1.0×` / highlighted `0.85×` speed toggle, plus a secondary group with the violet take-replay circle and score + four-bar meter pill that can wrap below on narrow widths), an inline four-metric Azure summary strip (`Acc / Comp / Flu / Pro · Full report ›`), collapsible borderless key-note rows for saving chunks to Vocabulary, and a `⋯` overflow menu for editing, copying, bulk-saving chunks, **Save to Library** (imports the active variant MP3 as `provider = 'craft'` with fail-closed Spec 030 alignment per ADR-0063 and opens it in Echo Player), **Download audio** (exports the MP3 via `saveOrShareFile` — save dialog on desktop, share sheet on mobile; silent on cancel), and deleting (with five-second undo). When a card's active text has at least two sentences whose word sequence matches `alignmentJson`, tapping any non-flagged sentence (or non-flagged word in IPA mode) seeks and plays from that sentence's start timestamp while wavy-underlined flagged words still open the Azure pronunciation assessment report ([`craft_entry_sentences.dart`](../../lib/features/craft/presentation/widgets/craft_entry_sentences.dart)). Toggling play on the active entry/variant/speed pauses and resumes in place instead of restarting from zero. **Daily Echo** steps through today's entries and dims unfocused cards.
- **Mini-Echo takes and assessment:** Stopping a Mini-Echo retains the take at `{appSupport}/craft_takes/craft_echo_{entryId}.wav` (only the latest take per entry is kept; the entry id is sanitized into the filename; retention is staged through a `.part` file and renamed into place, so a failed copy never damages the previous take) before scoring, so a failed assessment still leaves a replayable take that `assessRetainedTake` can score later. The reference text/variant is captured when recording starts, persisted with the take before scoring, and retries score against that reference (or refuse a variant mismatch). When a soft delete is finalized (the undo window closes), the retained take is deleted with the entry; an undo keeps it. Synced tombstones delete the retained file before dropping the row, and an orphan sweep (on build and sign-in) removes `craft_takes` files no live row references. The Azure result persists locally in `craft_entries.lastAssessmentJson` (+ `lastAssessmentVariant`, `lastTakePath`; schema v24, local-only — the sync payload still carries just the best score and practice count). Assessment commits are conditional: the result is discarded if the account changed mid-flight, the entry was deleted, or its reference text changed, and the write is a field-specific UPDATE that only matches still-live rows. A server-wins merge preserves the local columns like `alignmentJson` only while the scored variant's text is unchanged remotely; a remote rewrite of that text clears them. `miniEchoFeedbackFor` serves the in-memory feedback first and the stored one after a restart, scoped to the variant and reference text it was scored against, so switching variants or rewriting hides stale word underlines. Tapping the score badge, the inline Azure summary strip, or any wavy-underlined word opens the player's shared full Azure assessment report (see [Shadow reading](shadow-reading.md#pronunciation-assessment-azure)) with take replay and optional `initialSelectedWord` pre-selection; an unscored retained take shows a **Run pronunciation assessment** retry action instead, and the violet take-replay circle replays the take through the ADR-0003 `RecordingPreviewPlayer` without touching card TTS state (any card TTS start stops take preview first).
- **Focused entry and hotkeys:** The workbench has one focused entry (`focusedEntryId`, highlighted like the Daily Echo current card). It defaults to the newest entry, follows card interactions, stream-completion autoplay, and Daily Echo navigation, and falls back to the next-newest when the focused entry is deleted. The `craft` hotkey scope (Space play/pause, R record/stop, G replay take, V view assessment — all customizable) acts on the focused entry; see [Hotkeys](hotkeys.md#behavior). Escape cancels an in-flight Mini-Echo recording like the voice-dock capture, and leaving the route mid-take discards it instead of popping. A take whose recorder is still starting (`startingEchoEntryId`) is tracked from the first tap: R, Escape, back, or leaving the screen cancels the pending start, and a recorder that finishes starting afterwards is stopped and discarded.
- **Streaming and sync:** `POST /api/v1/ai/craft` sends `entry_created`, `source`, `rewrite_done`, `audio_ready`, `long_text_handoff`, and `done` events. The controller reconciles the streaming card with the local row (or hands long voice transcripts off to Draft Review). See [Craft entry sync](sync.md#craft-entries) for later edits, cursor pulls, and deletions.
- **Long text:** More than 250 normalized characters or more than three sentences routes into Draft Review via `POST /api/v1/ai/craft/prepare`, where the learner can choose **Translate & Save to Audio Library** (`mode: 'library_script'`) or **Extract Key Cards (3–5)** (`mode: 'extract_cards'`). Library script output synthesizes through the shared TTS provider (which may be BYOK), saves a Library audio item with a timed transcript via `CraftLibraryRepository`, and opens it in the player with autoplay and no session restore.

| Area | Entry point |
| --- | --- |
| Screen and card | [`CraftScreen`](../../lib/features/craft/presentation/craft_screen.dart), [`CraftEntryCard`](../../lib/features/craft/presentation/widgets/craft_entry_card.dart) |
| State and facade | [`CraftEntriesController`](../../lib/features/craft/application/craft_entries_controller.dart) (the provider facade), [`CraftEntriesState`](../../lib/features/craft/application/craft_entries_state.dart) |
| Streaming | [`CraftSseStreamRunner`](../../lib/features/craft/application/craft_sse_stream_runner.dart) (one-at-a-time SSE lifecycle), [`CraftStreamSession`](../../lib/features/craft/application/craft_stream_session.dart) (event reducers), [`CraftCaptureSession`](../../lib/features/craft/application/craft_capture_session.dart) (mic channels) |
| Playback and undo | [`CraftEntryPlaybackCoordinator`](../../lib/features/craft/application/craft_entry_playback_coordinator.dart) (pause/resume/seek, `ensureEntryAudioFile`, `playFromOffset`), [`CraftEntryTombstoneCoordinator`](../../lib/features/craft/application/craft_entry_tombstone_coordinator.dart) |
| Takes and capture | [`CraftCaptureCoordinator`](../../lib/features/craft/application/craft_capture_coordinator.dart) (single voice-dock + Mini-Echo capture state machine, 60 s limit), [`CraftMiniEchoService`](../../lib/features/craft/application/craft_mini_echo_service.dart) (retained-take files, orphan sweep, take preview, Mini-Echo assessment), [`CraftSessionEnv`](../../lib/features/craft/application/craft_session_env.dart) (narrow environment seam) |
| Mini-Echo assessment surface | [`craft_mini_echo_assessment.dart`](../../lib/features/craft/presentation/craft_mini_echo_assessment.dart) (opens the shared player assessment dialog for a retained take) |
| Hotkey commands | [`craft_hotkey_commands.dart`](../../lib/features/craft/application/craft_hotkey_commands.dart) (`craft.togglePlay` / `craft.toggleRecording` / `craft.playRecording` / `craft.toggleAssessment`, gated on `/craft` + focused entry) |
| Failure and locale mapping | [`craft_failure_mapper.dart`](../../lib/features/craft/application/craft_failure_mapper.dart), [`craft_target_locale.dart`](../../lib/features/craft/application/craft_target_locale.dart), [`craft_entry_alignment.dart`](../../lib/features/craft/application/craft_entry_alignment.dart), [`craft_entry_sentences.dart`](../../lib/features/craft/presentation/widgets/craft_entry_sentences.dart) |
| Audio cache | [`CraftAudioCache`](../../lib/features/craft/application/craft_audio_cache.dart) |
| Cloud requests | [`CraftAiApi`](../../lib/data/api/services/ai/craft_ai_api.dart), [`CraftEntriesApi`](../../lib/data/api/services/craft_entries_api.dart) |
| Local rows and older Library audio | [`CraftEntryDao`](../../lib/data/db/daos/craft_entry_dao.dart), [`CraftLibraryRepository`](../../lib/features/craft/data/craft_library_repository.dart) |
| Regression checks | Controller tests ([stream/draft](../../test/features/craft/application/craft_entries_stream_and_draft_test.dart), [playback/echo](../../test/features/craft/application/craft_entries_playback_and_echo_test.dart), [mini-echo/assessment](../../test/features/craft/application/craft_entries_mini_echo_assessment_test.dart), [voice capture](../../test/features/craft/application/craft_entries_voice_capture_test.dart), [tombstone/sweep](../../test/features/craft/application/craft_entries_tombstone_and_sweep_test.dart)), [hotkey command tests](../../test/features/craft/application/craft_hotkey_commands_test.dart), [card tests](../../test/features/craft/presentation/craft_entry_card_test.dart), [stream session tests](../../test/features/craft/application/craft_stream_session_test.dart), [SSE parsing tests](../../test/data/api/services/ai/craft_ai_api_test.dart), [schema upgrade tests](../../test/data/db/migration_23_craft_entries_test.dart) + [v24](../../test/data/db/migration_24_craft_mini_echo_test.dart) |

`craftEntriesControllerProvider` stays the only facade: `CraftScreen` and the
hotkey commands call the notifier, and nothing downstream changed when the
controller's lines were decomposed into cohesive units
([#1637](https://github.com/baizhiheizi/enjoy_player/issues/1637),
[#1657](https://github.com/baizhiheizi/enjoy_player/issues/1657)):

- **`CraftEntriesState`** (with `CraftMiniEchoFeedback` and the fallback voice
  catalog) lives in `craft_entries_state.dart`; presentation imports the value
  types from there, not from the controller.
- **`CraftStreamSession`** owns the SSE subscription and reduces the six
  stream events through `reduceCraftStreamStep` over a `CraftEntryModel`
  accumulator, Riverpod-free. The controller keeps `ref.mounted` gating,
  persistence, and auto-play; the streaming-status strings
  (`transcribing` / `rewriting` / `synthesizing`) are named constants shared
  with the card. A cancelled session's `run` completes as incomplete instead
  of hanging, so a disposed controller can no longer leak a waiting
  `submitText` future.
- **`CraftCaptureSession`** owns each capture channel's mic lifecycle (a
  fresh `MicCaptureSession` per start), the shared temp directory, and the
  amplitude subscription; `craftCaptureActive` stays a controller-owned
  global because `modal_close_hotkey_command.dart` reads it. The 10 Hz
  amplitude ticks publish to the `craftCaptureAmplitudeDb` listenable
  instead of `CraftEntriesState`, so capture never rebuilds the feed —
  only the dock/HUD meters listen.
- **`CraftSessionEnv`** (`craft_session_env.dart`) is the narrow 5-member
  environment seam (`isMounted`, `currentUserId`, lazy `readDatabase()`,
  `patchState`, `enqueueSync`) shared by all Craft 2.0 coordinators/services,
  replacing per-coordinator closure-bag scopes.
- **`CraftEntryPlaybackCoordinator`** owns the card audio engine, its
  completion subscription, on-demand synthesis, the cache fetch, variant
  switches, and background alignment over `CraftSessionEnv` + direct readers,
  with explicit generation and `currentUserId` epoch guards covering
  synthesis, download, playback start, and background alignment so
  `stopPlayback()` or account switches abort in-flight work cleanly.
- **`CraftEntryTombstoneCoordinator`** owns soft-delete tombstones and the
  5-second undo debounce; the `Timer` is injectable for fake-clock tests.
- **`CraftCaptureCoordinator`** owns the single mic-capture state machine
  (`idle`, voice starting/recording/stopping, echo starting/recording/stopping),
  generation/user-id guard, 60-second limit timer, capped-clip claim race, and
  `craftCaptureActive` publishing. `CraftEntriesController.cancelActiveCapture`
  cancels any active voice or Mini-Echo capture through one call.
- **`CraftMiniEchoService`** owns retained-take file lifecycle (per-user
  `craft_takes` directory, staged `.part` retention, pending-delete records,
  orphan sweep), take-preview playback (`RecordingPreviewPlayback`), and
  Mini-Echo assessment/persistence over `CraftSessionEnv`.
- **`CraftSseStreamRunner`** owns the one-at-a-time SSE lifecycle (previous
  stream cancel, provisional entry, step/failure publication) over
  `CraftSessionEnv`; persistence and autoplay stay controller callbacks.
- Pure mappings (`craftFailureFromSseError` / `mapCraftFailure`,
  `canonicalCraftTargetLocale` / `craftBaseLanguage`) live in their own
  files with direct unit tests; the forced-alignment runner seam moved to
  `craft_entry_alignment.dart`.

## Shared Library Audio & Retired Craft 1.0

The legacy Craft 1.0 Express/Advanced flow (`CraftController`, stage widgets, `CraftHistoryScreen`, and `/craft/history`) was retired in [ADR-0118](../decisions/0118-retire-craft-v1.md). Existing `provider = 'craft'` library media and Craft 2.0 long-text routing share the infrastructure below.

### Navigation & Preferences

- **Entry points ([ADR-0061](../decisions/0061-craft-first-class-history.md) §1–2):** `/craft` is reachable from the Home header `Craft` action, the `global.craft` (`c`) hotkey (`GlobalCraftHotkeyCommand`, disabled on `/player/*` and `/youtube/*`), and the Import chooser (`Craft from text…`).
- **Remembered preferences:** `CraftPreferencesCtrl` (keepAlive, per-user) persists a JSON blob under `SettingsKeys.craftPreferencesV1` (`craft.preferences_v1`) including `showIpa` and per-base-language voice IDs (non-empty trimmed strings; validated against the live voice catalog when loaded).
- **Text length gates:** [`craft_request.dart`](../../lib/features/craft/domain/craft_request.dart) defines `normalizeCraftText` (collapsing whitespace runs and trimming) and `meetsCraftMinTextLength` (at least 2 CJK/Kana/Hangul runes or 4 non-whitespace runes).

### Long-Text Library Synthesis & Alignment

Long text (> 250 normalized characters or > 3 sentences) routes through `_routeLongTextToLibrary` in `CraftEntriesController`, using `craftSynthesizerProvider` (`CraftTtsServiceSynthesizer` over `ttsServiceProvider` — Enjoy worker Azure token + native `packages/azure_speech`, or BYOK TTS) and `CraftLibraryRepository`:

- **Word-segmented transcript:** [`word_boundary_segmenter.dart`](../../lib/features/craft/domain/word_boundary_segmenter.dart) groups Azure `WordBoundary` events into shadow-friendly lines (1.5–6 s target, 7 s hard cap; punctuation → gap → duration cap).
- **Solid timings only ([ADR-0063](../decisions/0063-craft-blank-transcript-without-solid-timings.md)):** A primary AI transcript (`source = 'ai'`) is written only when word boundaries produce ≥1 non-empty line; otherwise `primaryTimelineJson: null` is saved and the audio item opens in the player with manual ASR generation available (`launchAsrGeneration`).
- **Save-time alignment ([ADR-0073](../decisions/0073-craft-timeline-enrichment.md) / [ADR-0076](../decisions/0076-stacked-ipa-player-controls.md)):** [`CraftTimelineEnricher`](../../lib/features/craft/application/craft_timeline_enricher.dart) runs the shared alignment pipeline ([`align_lines_to_pcm.dart`](../../lib/data/subtitle/align_lines_to_pcm.dart)) fail-closed to attach nested word/phone spans.
- **Deduplication & provenance:** `CraftLibraryRepository.findExistingCrafted` deduplicates by `SHA-256(sourceFlag | learningLanguage | normalizedText | voice)`. Both `importCraftedFromText` and `updateCraftedFromText` share [`finalizeLocalMediaWrite`](../../lib/data/files/local_media_post_write.dart) with `MediaLibraryRepository` (app-managed media GC, background duration probe, and sync enqueue). [`removeCraftHistoryRecord`](../../lib/features/craft/data/craft_library_repository.dart) clears Craft provenance via `MediaRegistry.clearAudioCraftProvenance` (`AudioDao.clearCraftProvenance`: conditional `UPDATE` setting `Audios.provider` from `'craft'` to `'user'`) and enqueues a sync update while keeping the audio and transcript in the library ([ADR-0062](../decisions/0062-craft-history-remove-keeps-audio.md)).

### Cross-platform Sync (Crafted Audio Cloud Sync, [ADR-0081](../decisions/0081-crafted-audio-cloud-sync.md))

Crafted audios (`provider = 'craft'`) are uploaded automatically to cloud storage so they play across devices, while `provider = 'user'` and `'youtube'` rows remain excluded:

- **Trigger:** `CraftAudioCloudUploader.uploadIfNeeded()` runs inside `SyncUploadService.uploadAudio()`, uploading via `DirectUploadsApi.uploadBlob` and attaching `signedId` to `POST /api/v1/mine/audios`.
- **Idempotency & UI badges:** Skips rows that already have `mediaUrl`; `MediaCardSyncBadgePill` shows Synced (`mediaUrl != null`), Pending sync (`syncStatus == 'pending'`), or Local only.
- **Scope guard:** Pinned by `test/features/sync/sync_upload_service_crafted_branch_test.dart`.

### Failure Handling

Failures map through the `CraftFailure` sealed hierarchy ([`craft_failure.dart`](../../lib/features/craft/domain/craft_failure.dart)) and render inline actions via `CraftInlineFailure` ([`craft_failure_card.dart`](../../lib/features/craft/presentation/widgets/craft_failure_card.dart)), keeping raw exception text out of user-visible copy (`CraftCreditsFailure` exposes the plans/packages CTA, `openAiSettings` links to `/settings/ai-providers`, `signIn` links to `/sign-in`).

## Related

- [ADR-0118: Retire Craft 1.0](../decisions/0118-retire-craft-v1.md)
- [ADR-0081: Crafted Audio Cloud Sync](../decisions/0081-crafted-audio-cloud-sync.md)
- [ADR-0062: Remove Craft history record keeps practice audio](../decisions/0062-craft-history-remove-keeps-audio.md)
- [ADR-0063: Craft blank transcript without solid timings](../decisions/0063-craft-blank-transcript-without-solid-timings.md)
- [ADR-0043: Craft from Text Import](../decisions/0043-craft-from-text-import.md)
- [ADR-0014: AI Capabilities Layer](../decisions/0014-ai-capabilities-layer.md)
- [ADR-0033: BYOK AI Provider Settings](../decisions/0033-byok-ai-provider-settings.md)
- [AI capabilities](ai.md)
- [Library](library.md)
- [Transcript](transcript.md)
- [Settings](settings.md)
