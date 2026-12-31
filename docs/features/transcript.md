# Feature: Transcript

Manual preview and sidecar discovery share [`prepareSubtitle`](../../lib/data/subtitle/subtitle_preparation.dart) for gated decoding, parsing and bilingual splitting. ASS/SSA retains dialogue events for splitting and builds the unsplit preview lines only on demand.

## MVP behavior

Automatic sidecar import only adds missing user tracks. A new primary track can be added without replacing a saved translation with the same ID. Confirmed manual imports can still replace either track.

- Primary transcript = `echo_sessions.transcript_id` for the latest session on `(targetType, targetId)` (same id as library media row).
- **Track list stream** ([`TranscriptRepository.watchTracks`](../../lib/features/transcript/data/transcript_repository.dart)) exposes `List<TranscriptTrack>` per media id and is consumed through `allTranscriptsForMediaProvider`. Each `TranscriptTrack` defines **value equality** across its 7 fields (`id`, `targetType`, `targetId`, `language`, `source`, `label`, `trackIndex`), and the stream applies [`StreamDistinctExt.distinctBy`](../conventions.md#stream-dedupe-long-live-streams) with an element-wise list comparator so identical Drift re-emissions (e.g. an `echo_sessions` bump that doesn't change the resolved track list) never reach Riverpod listeners. Always-mounted consumers like `TransportCcButton` (the transport-bar CC indicator) only rebuild on real track changes — see `test/features/transcript/transcript_tracks_dedupe_test.dart` (9 pinning tests for skip-on-no-op and re-emit-on-real-change).
- Import `.srt` / `.vtt` / `.ass` / `.ssa` via `SubtitleParserFacade` (`SrtParser`, `VttParser`, `AssParser`) storing JSON in `transcripts.timeline_json`. `AssParser` (`lib/domain/subtitle/ass_parser.dart`) reads `[Events]` `Format:` column order, strips override tags and `{\p1}...{\p0}` vector drawing spans, converts `\N`/`\n` to line breaks and `\h` to spaces, and sorts dialogue events by `(startMs, endMs, layer, sourceOrder)`. External files and extracted temporary files are byte-decoded through `decodeSubtitleBytes` (`lib/data/subtitle/subtitle_encoding.dart`) supporting UTF-8 (with or without BOM), UTF-16LE/BE (BOM and null-byte heuristic), and GBK/GB18030 (pure-Dart split-plane 2-byte table in `gb18030_table.dart` plus 4-byte algorithmic ranges). Imports use `source: user` and a user-chosen BCP-47 **language** (one row per `(target, source, language)` via deterministic id).
- **Import runs off the UI isolate above 16 KB** so sidecar import at media open and manual import previews never block frames: byte decode (`decodeSubtitleBytesGated`), subtitle parse (`SubtitleParserFacade.parseWithHintGated` / `parseAssEventsGated`), and bilingual split (`splitBilingualLinesGated` / `splitBilingualAssEventsGated`) each cross the same `kParseSubtitleComputeBytes` / `kDecodeSubtitleComputeBytes` / `kSplitBilingualComputeChars` threshold and return identical results to their synchronous forms (pinned by `subtitle_gated_pipeline_test.dart`; stage costs in `subtitle_import_pipeline_perf_test.dart` — a 6 000-cue bilingual `.ass` previously blocked the caller isolate ~61 ms in parse + split + decode, now ~0 with a ≤1.6 ms compute hop per stage).
- **Bilingual split & preview** (`lib/domain/subtitle/bilingual_subtitle_splitter.dart`, `import_subtitle_preview_dialog.dart`, `import_subtitle_preview_flow.dart`): multi-line cues and dual-style simultaneous `.ass`/`.ssa` dialogue pairs with contrasting scripts are detected automatically. When detected during manual import, the preview dialog shows the detected encoding, cue count, split vs. single-track mode (split on by default), swap primary/translation control, editable language tags, and up to 3 sample cue pairs. Splitting persists the target practice lines as the session primary track and the translation lines as a separate `source: user` secondary track (`TranscriptRepository.importSubtitleLines`) so shadow reading and dictation only compare the practice track. Sidecar bilingual files apply the same split automatically.
- **Nested word/phone spans** ([ADR-0070](../decisions/0070-nested-transcript-timeline.md), [ADR-0073](../decisions/0073-craft-timeline-enrichment.md), [ADR-0074](../decisions/0074-karaoke-word-highlight.md), [ADR-0075](../decisions/0075-word-level-practice.md), [ADR-0076](../decisions/0076-stacked-ipa-player-controls.md), [ADR-0078](../decisions/0078-on-demand-transcript-enrichment.md)): a cue MAY include optional `timeline` (word spans), each word MAY include `phones` (IPA + optional seconds), matching enjoy web `TranscriptLine` / `TranscriptWord`. Import, YouTube captions, and ASR write line-only `{text, start, duration}` until the learner taps **Generate** in the CC sheet; **Craft save always attempts** on-device enrichment (failure keeps line timings or a blank transcript, without blocking save). **Highlight current word** (`transcript.karaokeHighlight`, default off) and **Show pronunciation (IPA)** (`transcript.ipaOverlay`, default off) toggle in the **CC subtitle sheet**, not Settings, and are gated: karaoke only with timed words on **owned** media (trusted local file or the learner's cloud `mediaUrl`; not YouTube), IPA only with phone labels, and preference values are not wiped when a track cannot paint. When the primary track has lines but enrichment is incomplete (no nested words, or owned media missing timed words/phones), the same card shows an enrich tile (owned: timed words + IPA from this item's audio, including cloud-library URLs via FFmpeg; YouTube: IPA labels only, no video download). With IPA on, each word is a stacked column (orthography + IPA under Noto Sans in the echo orange accent; tap IPA to seek-and-play only with a usable media window); karaoke with IPA on uses a bottom border on the active word, overlay off keeps in-place highlight. Lookup text stays orthography; line identity, echo, auto-translate and blur stay line-level; IPA MUST NOT auto-reveal a blurred cue or leak through blur; there is no first-play / backfill alignment. See [Alignment engine](#alignment-engine-craft-save--on-demand-enrich).
- Tap line → seek + optional echo region update (via `PlayerInteractions`) **except** on the **active** cue and cues inside the **echo window**, where the row is **selectable** for dictionary lookup (no tap-to-seek on those rows). See [dictionary-lookup](dictionary-lookup.md).
- **Track / import entry**: Use the player **CC** control (opens subtitle sheet). While cloud fetch runs and no tracks exist yet, the CC icon shows a **spinner**; when tracks exist, a **badge** appears. The transcript panel shows **Fetching subtitles…** during load, **friendly error + Retry** on failure (with YouTube-specific guidance `transcriptErrorYoutubeHint` and an in-place **Set language** button when the YouTube row's language is still unknown), and the confirmed empty state only after resolution completes. Manual **Extract** / **Add subtitle** / **Refresh from cloud** actions show inline spinners (picker and empty state). Error retries and **Refresh from cloud** when no tracks exist keep `bypassCache: false` so Tier 1 cache is checked before direct InnerTube fetch; explicit refreshes when tracks already exist pass `bypassCache: true`.
- Subtitle track picker: **narrow** viewports use a draggable **Enjoy** bottom sheet; at **≥ `breakpointRail` (900px)** the same UI opens as a **centered dialog** (max width 560) for mouse-first layouts. The sheet body no longer nests an extra **SafeArea** (the modal already applies safe-area padding). **Loading** differs by presentation: the narrow sheet uses the shared scrollable `SkeletonTranscript`, while the wide dialog uses a bounded column of four `Skeleton.*` rows so it remains valid inside the dialog's `SingleChildScrollView`. **Error** / **empty** states: errors show **friendly** title + hint strings plus **Retry** (raw exception text is not surfaced in the primary message). Each track row is a **compact single-line tile**: leading radio, title, compact provider + language `MetaChip` pills on the same baseline, and a trailing delete `IconButton`; unselected rows are borderless with a 1px bottom divider, selected rows show a tinted card so many captions fit the picker viewport. Each track shows **provider** (`official` / `auto` / `ai` / `user`) and language. **Deleting** any transcript clears `echo_sessions` primary/secondary references when that track was selected, reassigns primary using **source priority** (`official` → `auto` → `ai` → `user`, then `createdAt`), and clears secondary if it would duplicate the new primary.
- **Dictionary / translation lookup** ([ADR-0019](../decisions/0019-transcript-dictionary-lookup.md)): opened from transcript text selection. **Narrow**: `showEnjoySheet` + `DictionaryLookupSheet` (draggable). **Wide (≥ rail breakpoint)**: `showEnjoyDialog` with the same content in a bounded **dialog** (no double safe-area wrapper on the sheet body).
- **Import subtitle language** dialog: the language field uses a visible **label** (`subtitlesImportLanguageFieldLabel`) in addition to the hint copy.
- **Generate / re-generate transcript (ASR)**: local files with no transcript
  expose **AI transcript** in the empty state; remote media (including YouTube)
  show a tailored hint explaining that ASR is unavailable for remote sources, with
  UI actions scoped to what is available for that source type. The subtitle picker
  always exposes AI transcript or Re-generate depending on whether an `ai` track
  exists. See `TranscriptEmptyState` (`transcript_empty_state.dart`) for the
  local vs remote branching (`noTranscriptHint` / `noTranscriptHintRemote`).
  Generated lines are stored as a first-class `source: ai` track and made
  primary. Re-generation uses the same deterministic row id, preserving the
  active echo-session reference while replacing the timeline in place. Remote
  and YouTube sources are rejected before ASR starts. See [ASR generation](asr.md).
- **Accessibility**: `TranscriptScrollableList` exposes a **list** semantics label. Each `TranscriptLineTile` exposes a **combined** semantics label (timestamp + snippet, with optional state prefix for current line / echo region). When `AppLocalizations` is absent (e.g. bare widget tests), semantics fall back to non-localized cue text only.
- **Cloud transcripts**: In the **background when you open** a library item, the app runs **`resolveOnOpen`**: auto-select primary when tracks exist, import adjacent **sidecar** `.srt`/`.vtt`/`.ass`/`.ssa` for local files (splitting bilingual sidecars automatically), auto-extract embedded text subtitle streams on local video when no tracks exist yet, then call `/api/v1/transcripts` when signed in. Fetch lifecycle is observable in the UI (**CC spinner**, transcript panel **Fetching subtitles…**, picker banner). Outcomes persist in `transcript_fetch_states` (`lastStatus`, `lastError`). Cloud fetch runs once per target until **Refresh transcripts from cloud** in the picker. The same scheduling runs alongside opening the media engine (not gated on the play button). **Signed-out** users still get sidecar import, embedded auto-extract, and primary auto-select; cloud fetch is skipped.
- **YouTube (Worker)**: For rows that resolve to YouTube playback (`provider` / URL / `vid` inference), the app currently speaks to the Enjoy Worker **cache-only** API (see [ADR-0049](../decisions/0049-youtube-language-aware-captions.md) and [ADR-0036](../decisions/0036-youtube-bilingual-transcripts.md)).
  - **Lookup** (`YoutubeTranscriptsApi.getCachedTranscript`, `YoutubeTranscriptsApi.listCachedTranscripts`, `TranscriptRepository._fetchWorkerCachedTranscript`, `TranscriptRepository._listWorkerCachedTranscripts`): when `videos.language` is known, the app calls `GET /youtube/transcripts?videoId&language` first; on 404 or empty body it falls back to `GET /youtube/transcripts?videoId` (all cached tracks) and hits Tier 1 immediately if any cached track matches `videos.language` broadly (`matchesLanguageBroad`). When `videos.language` is missing or `und`, the app calls `GET /youtube/transcripts?videoId` directly, stores all cached tracks, finalizes via `_finalizeYoutubeTracks` (picking the primary track via `selectAndAssignPrimaryTranscript` and conditionally auto-backfilling `videos.language` through the `backfillVideoLanguage` seam or `patchVideoLanguageIfUnknown` — only when the live row is still unknown, so concurrent user edits are never overwritten; enqueuing sync when the video is synced, without clearing `transcript_fetch_states`). If no cached track matches a known `videos.language`, the client falls through to Tier 2 InnerTube fetch; if Tier 2 fails or yields zero tracks while cached tracks in other languages exist, those cached tracks are served as a graceful fallback while persisting `lastStatus = 'fallback'` (instead of `'success'`) so later opens still retry for the requested language and upgrade the primary when it arrives (unless the user explicitly selects a track via `setActiveTranscript`, which promotes `'fallback'` to `'success'`). Correcting language clears fetch state and coalesces `resolveAfterLanguageChange` behind any in-flight resolve (and `TranscriptFetchCtrl._runResolve` delegates to `PlayerMetadataService.patchLanguageIfUnknown` when `detectedLanguage` arrives) so the player updates in place without being dropped by the single-flight gate. The worker origin defaults to `https://worker.enjoy.bot` (`kDefaultAiApiBaseUrl` in `lib/data/db/settings_keys.dart`); users can override it via the **AI API base URL** setting in Developer settings, or tap **Use API URL** to make the AI URL follow the main API URL (in-memory until the next override).
  - **Upload** (`YoutubeTranscriptsApi.uploadTranscript`, `TranscriptRepository._uploadToWorkerAfterDirectFetch`): a client-side InnerTube fetch result is sent to `POST /youtube/transcripts` as `fire-and-forget`. The body carries `format: "enjoy"`, `videoId`, `language`, `captionFetch` (derived from `source`: `official` → `official`, anything else → `auto`), `source`, `timeline`, optional `metadata`, and `generatedAt` (ISO 8601 UTC). `ApiClient` converts camelCase keys to snake_case on the wire (`format`/`video_id`/`language`/`caption_fetch`/`source`/`timeline`/`generated_at`). `videoId` is `VideoRow.vid` when it matches the Worker's 11-character YouTube id pattern (`^[a-zA-Z0-9_-]{11}$`); otherwise the client falls back to `youtubePlaybackVideoId(...)` derived from provider / `mediaUrl` / source. `language` is the base subtag from `workerLanguageBase`. A failed upload (`false` or throw) is not lost: the full upload body is enqueued as a `kind: youtube_upload` `sync_queue` row (entity `video`, deduped per `videoId/language`) **through the shared job-shaped sync enqueue seam ([`syncEnqueueJobProvider`](../../lib/features/sync/application/sync_providers.dart)), which schedules an immediate queue drain when signed in — the retry does not wait for `SyncCtrl`'s 5-minute timer** (issue #749) — and is retried by the `SyncEngine` queue drain (issue #717), subject to the queue's [`SyncRetryPolicy`](../../lib/features/sync/domain/sync_retry_policy.dart) retry backoff (issue #752).
  - **Validation** (worker, `apps/worker/src/routes/youtube/_validation.ts`): the worker rejects uploads missing `format`, `caption_fetch`, or `generated_at`, or with `caption_fetch` outside `auto`|`official`. The Dart client therefore **always** includes these three fields; transport/validation failures are swallowed and treated as a no-op (`uploadTranscript` returns `false`, callers ignore it).
  - **Profiles** (`YoutubeTranscriptsApi.fetchClientProfiles`): the worker exposes the current YouTube InnerTube client profiles at `GET /youtube/client-profiles`, returning a `{"version", "profiles"}` envelope. Each profile on the wire is `{name, version, client_name_header, user_agent, context}` (`name` = InnerTube client name like `IOS`; `version` = client version). `ApiClient` snake→camel converts keys; `ClientProfile.fromJson` maps that shape (and the local camelCase cache shape) into `ClientProfile`, using `castJsonObjectOrNull` for nested `context`. The client then runs `resolveCaptionClientProfiles`: remote versions overwrite matching built-ins, missing preferred clients (`ANDROID_VR`, `MWEB`, …) are gap-filled from `kBuiltInClientProfiles`, and the list is reordered into the caption ladder (`IOS` → `ANDROID_VR` → `ANDROID` → `MWEB` → `WEB`). On envelope loss / transport error / empty usable list the call uses built-ins alone. Profiles are spoofed YouTube clients — they are **not** selected from the Flutter host OS.
  - **Worker transit logging** (`YoutubeTranscriptsApi`, logger `YouTubeTranscripts`): every cache GET, upload, and profile fetch downgrades the API result on exception (so callers keep their fire-and-forget contract) but logs at **WARNING** with the offending video id / language / source / line count. A swallowed upload is otherwise invisible — operators need a production signal whenever a Windows fetch → Android cache miss silently regresses, so the failure is intentionally not silenced at the log layer. Look for entries like `worker upload failed for <videoId>/<language>` in `debugPrint`, logcat, and the rotating log file when triaging "captions work on Windows but never appear on Android" reports.
  - **Historical note** ([ADR-0036](../decisions/0036-youtube-bilingual-transcripts.md), issue #320): the worker previously exposed a poll-based `POST /youtube/transcripts` that the client drove with `pollTranscript` / `pollTranscripts`. That endpoint was retired upstream; the corresponding client methods were removed (dead code, no production callers) and the legacy 008 contract doc is gone — the cache-only API above is the supported contract.
  - **Label / metadata**: the stored transcript's `label` prefers `response.metadata.title` (trimmed, if non-empty); otherwise it falls back to the hardcoded (non-localized) string `"YouTube captions (<language>)"` where `<language>` is the same base subtag sent in the request.
- **Embedded subtitles (video)**: `EmbeddedSubtitleService.probeSubtitleStreams` inspects container subtitle streams (including MKV) and marks bitmap codecs (`hdmv_pgs_subtitle`, `dvd_subtitle`, `dvb_subtitle`, `vobsub`, `xsub`, etc.) as non-text so they are skipped during extraction. `resolveOnOpen` and `launchAsrGeneration` auto-extract embedded text streams when a local video has no tracks yet (before offering cloud ASR). Manual **Extract** remains available in the picker and transcript empty state; streams are saved as `source: user` (same uniqueness as imports) and extracted temp files decode via `decodeSubtitleBytesGated`. If `media_kit` has not listed subtitle tracks yet, the app falls back to **`ffmpeg -i`** stderr to find `Subtitle:` streams and demuxes with `-map 0:s:N`. **Windows / Linux**: Demux uses a CLI `ffmpeg` — next to the app (`ffmpeg.exe` on Windows installed from `windows/ffmpeg/ffmpeg.exe` when present at build time; `ffmpeg` next to the Linux executable or under its `lib/` for AppImage/desktop bundles) or **`ffmpeg` on PATH**. If neither is available, extraction no-ops; users can still import `.srt` / `.vtt` / `.ass` / `.ssa`. FFmpegKit is Android / iOS / macOS only — the vendored plugin ships no Windows/Linux implementation, so those platforms must never route through it. Details: [`windows/ffmpeg/README.md`](../../windows/ffmpeg/README.md).
- **Pre-ASR prompt & failure exits**: `launchAsrGeneration` checks for adjacent sidecar and embedded text subtitles via `TranscriptRepository.autoDetectLocalSubtitlesIfMissing` before starting cloud ASR. Before transcribing, `showAsrPreflightDialog` displays an approximate processing ETA and estimated credits count from `estimateAsrCostAndEta` (`lib/features/asr/domain/asr_estimate.dart`) alongside the long-form warning when duration is `>= 900s`. Non-credits ASR errors and empty-state subtitle import failures present `showImportFailureDialog` with **Retry**, **Choose subtitle file**, and **Try sample clip** (`/?sample=1`).
- **On-video subtitles**: Disabled by default (`SubtitleTrack.no()` after open + `SubtitleViewConfiguration.visible: false` on [`Video`](../../lib/features/player/presentation/layouts/video_player_layout.dart)); cues are shown in the transcript panel instead.
- **Markup**: SSA/HTML-like cues (`<font color="…">`, `<b>`, `<i>`, `<br>`, etc.) are parsed in the transcript panel via `parseSubtitleMarkup` (`lib/domain/subtitle/subtitle_markup_parser.dart`); colors and styles render as rich text instead of raw tags. A cue with no `<` and no `&` carries neither markup nor entities, so it comes back as one unstyled segment without touching the 256-entry parse cache — plain cues therefore no longer evict marked-up cues from it. The transcript tile derives the plain cue text once per build and reuses it for the karaoke range, the semantics snippet, and the blurred shape words. Entity decoding is shared with YouTube caption text through [`decodeHtmlEntity`](../../lib/core/utils/html_entities.dart) (issue #1634), so both decode the same named set plus decimal and hex (either case) character references; only each entry point's framing differs — the parser takes everything up to the next `;`, `htmlDecode` takes a regex match.
- **Line UI**: Each cue has a compact **meta row** (timestamp first; **recording count** badge with mic icon when shadow-reading takes overlap that cue by time range), then body text after a **2px** gap. Horizontal line padding is **16** from `EnjoyThemeTokens.transcriptLinePadding` (do **not** pass `EdgeInsets.horizontal` into `EdgeInsets.symmetric` — that getter sums left+right). Vertical padding comes from [`transcriptDensityOf`](../../lib/core/transcript/transcript_density.dart) `lineVerticalPadding`. Row backgrounds are **transparent** by default; **hover**, **active playback**, **echo-range**, and **active inside echo** use distinct tints (playback within the echo region blends echo orange with primary vs plain active vs echo-only lines).
- **Active-line rail**: the **active** playback line sits on a borderless `paper` tonal card with `shadowLift` and a **2.5px rounded directional start-edge voice bar** colored **original** blue in Listen and **you** violet in Echo/Dictate, with the line counter (`index / total`) tucked into the top-end corner (sharing the timestamp row on phone; zero extra row). Cues outside the active/echo set have no bar.
- **Secondary (translation) track hierarchy**: when a translation track is rendered alongside the primary line, it sits below the primary with a **2px left border** tinted `onSurfaceVariant @ 22%` to keep reads ordered without italic. Rendered through `Noto Sans SC` with the same CJK fallback chain as the primary track — see [app-ui § Typography](app-ui.md#typography).
- **Auto translate** ([ADR-0038](../decisions/0038-viewport-per-line-auto-translate.md), persistence from [ADR-0037](../decisions/0037-transcript-auto-translate.md), identity from [ADR-0039](../decisions/0039-auto-translate-primary-text-keyed-overlay.md)): the translation picker offers **Auto translate** after **None** (AI `source: ai` tracks are hidden from the generic list to avoid duplicate rows). Selecting it ensures a durable AI secondary track keyed by native language; the transcript list then calls `requestTranslateLine` for each built row with empty AI text (viewport / cache-extent driven, ≤2 concurrent). Finished lines are **cached in Drift** — scrolling away and back shows cached text without re-requesting. Display uses the **primary line index** (not time matching); each cue stores a `sourceKey` fingerprint of normalized primary text + language pair so edited primary text soft-invalidates that line. Identical primary lines can reuse a cached translation. Each translated line has an inline **refresh** control to re-translate that line only. In-flight lines show a compact “Translating…” placeholder. Coexists with YouTube bilingual secondary tracks and imported captions (those still use time-based matching). A credits exhaustion mid-run blocks the run (spec 045): the picker shows the shared friendly credits message — required vs. remaining credits when the worker envelope was parsed — with a **View plans & packages** action → `/subscription`; already-translated lines are kept and the run resumes after purchase.
  **Scheduling is one module** ([`auto_translate_line_request_policy.dart`](../../lib/features/transcript/application/auto_translate_line_request_policy.dart), issue #764): `shouldRequestAutoTranslateLine` decides eligibility — auto-translate on, no secondary text, not failed, and within `kAutoTranslateViewportWindow` of the playback highlight *or* the estimated scroll focus — while `scheduleAutoTranslateLineRequest` fires one frame later, **re-checking first** so a cue that scrolled out of the window during the frame is never requested. The list and echo card share it via `AutoTranslateRequestScope` (`viewport` vs `block`, where the rendered echo block is its own viewport).
  **The concurrency queue is one module** ([`auto_translate_line_queue.dart`](../../lib/features/transcript/application/auto_translate_line_queue.dart), issue #1290): `AutoTranslateLineQueue` owns the in-flight set, waiting order and force-refresh marks; `AutoTranslateCtrl` owns track hydration, line translation, and controller state directly: when a concurrency slot is free (`queue.hasFreeSlot`), `requestTranslateLine` and `retranslateLine` start translation immediately without anchor-distance pruning (so scroll-focus and echo-block requests run when idle); when all slots are busy, requests enter `queue.enqueue` + `queue.reprioritize` and `queue.drain()` dispatches them as slots free up, keeping ordering and concurrency rules unit-testable without Riverpod. `enqueue` keeps a re-translated line ahead (`preferFront`), `reprioritize` orders waiting lines by distance to the anchor and **drops** the ones a seek moved away from, and `drain` starts up to `kAutoTranslateMaxConcurrency` waiting lines, skipping failed ones. The picker providers live beside it in [`auto_translate_selection_providers.dart`](../../lib/features/transcript/application/auto_translate_selection_providers.dart).
- **Recording counts** read from local Drift (`recordings` table); when signed in, cloud metadata sync runs on media open ([`schedulePlayerOpenSideEffects`](../../lib/features/player/application/player_open_side_effects.dart)) and counts update live when new takes are saved in echo mode.
- **Auto-follow**: While the engine is **playing**, the list auto-scrolls when the target would be off-screen (`Scrollable.ensureVisible`). **Non-echo**: the **active cue** is brought into view with a mid-viewport bias (`alignment ~0.42`). **Echo mode**: the merged **echo block** (controls + cue card + shadow-reading stack) is the scroll target and is aligned to the **top** of the transcript viewport to leave more vertical room for the shadow panel. When paused, the list does not auto-scroll.
- **Echo region** (echo mode on): **Expand / shrink** controls sit **between** the transcript list and the shadow panel as separate rows (not inside the cue card). **Cue lines** use one merged rounded **transcript card**; **shadow reading** is a **compact stack** below with an **idle toolbar** (optional **share** slot on the left, pitch **icon** toggle, **centered** 44pt record FAB inside a 56pt hit/ring target, play + **more** menu **grouped at center**; **delete** is in the menu as a **list-style row** (leading delete icon, same column as take checkmarks), with a **confirm dialog** before removal), **pitch chart** when expanded (headerless body only), and **recording focus** (centered FAB + elapsed vs segment target; over-target warning only). Long hint is in the record control **tooltip** (shortcut + `shadowReadingHint`) — see [`ShadowReadingPanel`](../../lib/features/shadow_reading/presentation/shadow_reading_panel.dart). Take duration is derived from the **WAV header** (see [`wav_duration_ms`](../../lib/core/audio/wav_duration_ms.dart)). Take playback uses a dedicated **`media_kit`** preview player ([`recording_preview_player`](../../lib/core/audio/recording_preview_player.dart)), separate from lesson playback so the loaded lesson is not replaced. The share slot hosts [`SharePracticePosterButton`](../../lib/features/share_poster/presentation/share_practice_poster_button.dart); it is visible only when echo mode is active **and** recordings exist for the active target — see [ADR-0068](../decisions/0068-shadow-toolbar-share-button.md). The wavy mispronunciation underlines for a scored take come from `takeAssessmentNotesProvider`: notes are memoized per `(mediaId, recordingId, assessmentJson)` and the payload decodes once (off the isolate above 32 KB), so an Echo-card rebuild reuses the memo instead of re-parsing the assessment.

## Mobile density

Transcript list and echo-region chrome use [`transcriptDensityOf(context)`](../../lib/core/transcript/transcript_density.dart) to switch between full and compact values. Compact is selected when `isMobilePlatform` ([`lib/core/platform/mobile_platform.dart`](../../lib/core/platform/mobile_platform.dart)) is true (iOS / Android). Values are summarized below:

| Property | Desktop | Mobile |
|----------|--------:|-------:|
| ListView horizontal padding | 12 | 8 |
| ListView vertical padding | 8 | 4 |
| Transcript line vertical padding | 6 | 4 |
| Inter-line gap | 4 | 2 |
| Header-to-body gap | 2 | 2 |
| Primary-to-secondary gap | 4 | 2 |
| Secondary text left padding | 12 | 8 |
| Body line height | 1.45 | 1.35 |
| Secondary line height | 1.4 | 1.3 |
| Echo controls vertical padding | 4 | 2 |
| Echo card gap | 8 | 4 |
| Echo bottom-panel gap | 8 | 4 |
| Echo divider thickness | 1.0 | 0.5 |
| Echo control icon size | 20 | 16 |

Per-line padding, gutter widths, and lens type sizes come from [`TranscriptLensMetrics`](../../lib/core/transcript/transcript_lens_metrics.dart) (line 17.5 / current 22 on desktop, 15/18 in the video column, 16/19 on phones; the current line sits on a borderless paper card with a lift shadow and 2.5px voice bar), not from this density table. The density is resolved from each affected widget's `BuildContext` so the choice follows the live `defaultTargetPlatform` (no static-initialized token).

## Code layout

The subtitle track picker is split into focused modules under
[`lib/features/transcript/presentation/`](../../lib/features/transcript/presentation/),
organized by dependency layer (helpers → primitives → tiles → sections →
actions → action handlers → body → popover route → sheet). The public API is
unchanged; `showSubtitleTrackPicker`, `SubtitleTrackPickerSheet`, and
`SubtitleTrackPickerPresentation` continue to
be exported from [`subtitle_track_picker_sheet.dart`](../../lib/features/transcript/presentation/subtitle_track_picker_sheet.dart).

| File | Responsibility |
|------|----------------|
| [`subtitle_track_picker_helpers.dart`](../../lib/features/transcript/presentation/subtitle_track_picker_helpers.dart) | Pure helpers (`sheetHorizontalPadding`, `trackOptionPadding`, `trackPickerRadioTheme`, `trackLabel`, `findTrack`, `providerLabel`, `providerBadgeColors` — one neutral badge for every source), the `kExpandedTrackListMaxHeight` const, and the `PickerSection` enum. No widgets. |
| [`subtitle_track_picker_primitives.dart`](../../lib/features/transcript/presentation/subtitle_track_picker_primitives.dart) | `SubtitlePanelOverline`, `SubtitlePanelDivider`, `SubtitleToggleTile` (title over hint, switch at the end), and `MetaChip`. |
| [`subtitle_track_picker_tiles.dart`](../../lib/features/transcript/presentation/subtitle_track_picker_tiles.dart) | `TrackOptionTile<T>` (per-track radio row with provider + language chips and delete action) and `NoneOptionTile` (the explicit "none" row in the translation list). |
| [`subtitle_track_picker_sections.dart`](../../lib/features/transcript/presentation/subtitle_track_picker_sections.dart) | `CollapsibleTrackSection` (a flat track row — label over the selected track, chevron — that opens its list in place) and `SelectionSummary`. |
| [`transcript_actions.dart`](../../lib/features/transcript/presentation/transcript_actions.dart) | `TranscriptAction` + `watchTranscriptActions` — the one list of transcript actions owned by the player's ⋯ More menu (which actions apply to local / YouTube / audio / video, and their labels). `[CC]` pickers now strictly own tracks and display settings (the duplicate phone `subtitle_track_picker_actions.dart` list was removed). |
| [`subtitle_track_picker_sheet_action_handlers.dart`](../../lib/features/transcript/presentation/subtitle_track_picker_sheet_action_handlers.dart) | Free functions owned by the action list: `refreshCloudTranscripts`, `confirmAndDeleteTranscriptTrack`. Import / extract / generate live in their own modules so the transcript empty state shares one entrypoint per action. |
| [`import_subtitle_file.dart`](../../lib/features/transcript/presentation/import_subtitle_file.dart) | `pickAndImportSubtitleFile` — the **single** local-file import flow (file pick → language dialog → repository import → success notice), plus `kSubtitleImportExtensions` and the `SubtitleFilePick` seam. Shared by the picker sheet and the transcript empty state; always emits the `transcriptGeneration*` funnel with `source: local_file`. |
| [`download_transcript.dart`](../../lib/features/transcript/presentation/download_transcript.dart) | `downloadActiveTranscript` — the **single** transcript download flow (read active primary lines → format dialog → serialize → save/share → notice), with `TranscriptLinesLoad` / `TranscriptFormatPick` / `TranscriptExportSave` seams. Invoked from the player's **⋯ More** menu. |
| [`download_transcript_format_dialog.dart`](../../lib/features/transcript/presentation/download_transcript_format_dialog.dart) | `showTranscriptExportFormatDialog` — the SRT / VTT choice (`EnjoyPressable` rows over `showEnjoyAlertDialog`, ADR-0018 / ADR-0093); tapping a row resolves the format, dismissing resolves null. |
| [`subtitle_track_picker_sheet_body.dart`](../../lib/features/transcript/presentation/subtitle_track_picker_sheet_body.dart) | Top-level builders: `buildSheetHeader`, `buildTracksContent` (async data / loading / error wiring), `buildTrackListBody` (primary + translation radio groups, blocked-message callouts, translation track list), `buildDialogSkeletonLoading`. |
| [`subtitle_track_picker_popover_route.dart`](../../lib/features/transcript/presentation/subtitle_track_picker_popover_route.dart) | `subtitlesPopoverRoute` — the content-sized 384px raised-card popover anchored 10px under the top bar (ADR-0093 / ADR-0066), built on the shared `AnchoredPopoverRoute` (ADR-0018). |
| [`transcript_display_settings_sheet.dart`](../../lib/features/transcript/presentation/transcript_display_settings_sheet.dart) | `TranscriptDisplaySettingsSection` — the Display section: `TranscriptTypefacePicker` (Book / Clean), gated highlight + IPA switches, and `TranscriptEnrichmentCard` (progress with Cancel, or failure with retry). |
| [`transcript_typeface_scope.dart`](../../lib/features/transcript/presentation/transcript_typeface_scope.dart) | `TranscriptTypefaceScope` — swaps `TranscriptTypographyTokens` for `.clean()` when the typeface preference is Clean. |
| [`subtitle_track_picker_sheet.dart`](../../lib/features/transcript/presentation/subtitle_track_picker_sheet.dart) | Slimmed sheet: `SubtitleTrackPickerPresentation` enum, `showSubtitleTrackPicker` launcher, and `SubtitleTrackPickerSheet` + its state class. Owns the `PickerSection` expand/collapse state, secondary-selection routing, provider watches, and the sheet vs. dialog layout decision. |

Smoke coverage: [`subtitle_track_picker_sheet_test.dart`](../../test/features/transcript/subtitle_track_picker_sheet_test.dart) (dialog presentation with faked providers: empty-tracks hint plus primary + translation headers for a single track) and [`import_subtitle_file_test.dart`](../../test/features/transcript/presentation/import_subtitle_file_test.dart) (picker/dialog cancel, blank and trimmed languages, success notice, the `transcriptGeneration*` funnel, and a repository-wiring case asserting the persisted track). The split is recorded in [`2026-07-07-subtitle-track-picker-split-design.md`](../superpowers/specs/2026-07-07-subtitle-track-picker-split-design.md).

The scrollable transcript list is split the same way (issue #1005). The public
API is unchanged: `TranscriptScrollableList` stays in
[`transcript_scrollable_list.dart`](../../lib/features/transcript/presentation/transcript_scrollable_list.dart),
now a composition root (provider watches, `ref.listen` wirings, and the
`ListView.builder` scaffold with the blur-practice cache-extent constants).

| File | Responsibility |
|------|----------------|
| [`transcript_virtual_items.dart`](../../lib/features/transcript/application/transcript_virtual_items.dart) | UI-free render-item model: `buildTranscriptVirtualItems` collapses the echoed line range into one `TranscriptVirtualEcho` card slot, projects contiguous `TranscriptVirtualHighlightGroup` items when `★` filtering is on, and keeps every other line as a `TranscriptVirtualLine`. |
| [`transcript_auto_scroll_controller.dart`](../../lib/features/transcript/presentation/transcript_auto_scroll_controller.dart) | `TranscriptAutoScrollController` — the auto-follow engine: `ScrollController`, scroll-generation guard, rotating scroll-target `GlobalKey`s, manual-scroll suppression, and the jump-estimate → `ensureVisible` sequence. Owns `kTranscriptScrollAlignment` (0.42) and `kTranscriptScrollEstimateFactor`. |
| [`transcript_line_pipeline.dart`](../../lib/features/transcript/presentation/transcript_line_pipeline.dart) | Shared per-line pipeline behind both surfaces (list row and echo-region tile): `resolveAutoTranslateTextForDisplay` → request policy + frame-deferred scheduling → `TranscriptLineTile` with lookup / retranslate / seek wiring. `TranscriptLineTileScope` carries each surface's policy once per build — request scope, anchor **resolvers** (never per-row closures, issue #764), schedule re-check, mounted guard — and returns the resolved display values so cache-keying callers can reuse unchanged tiles. |
| [`transcript_line_item_builder.dart`](../../lib/features/transcript/presentation/transcript_line_item_builder.dart) | `buildTranscriptListItem` + `TranscriptListItemScope`: one virtual item → one row (echo card, echo-loop edge rows, active-line keying; auto-translate resolve + request scheduling via the shared pipeline scope). |

### Download transcript (SRT / VTT export)

**⋯ More → Download transcript…** (canvas v30, issue #921) saves the active
primary transcript as a subtitle file. The entry appears in the player's **⋯
More** menu (on both desktop and phone) through the shared
`watchTranscriptActions` list, and only when a transcript row exists for the
media (the cheap boolean `transcriptHasLinesForMediaProvider`, so line-level
rewrites never reshuffle the menu; an empty primary still surfaces the
empty notice on tap). The flow
([`download_transcript.dart`](../../lib/features/transcript/presentation/download_transcript.dart))
reads the primary lines and the media title, asks for the format
([`showTranscriptExportFormatDialog`](../../lib/features/transcript/presentation/download_transcript_format_dialog.dart)),
serializes, and hands the bytes to the platform save dialog (desktop,
`FilePicker.saveFile`) or share sheet (iOS / Android, `share_plus`) — the same
IO shape as the diagnostics, Anki, and practice-poster exports, all through the
shared
[`saveOrShareBytes`](../../lib/core/platform/file_share_export.dart)
helper.
The file is named after the media title
(`transcriptExportBaseName` in
[`subtitle_filename.dart`](../../lib/domain/subtitle/subtitle_filename.dart):
filesystem-invalid characters become spaces, whitespace collapses, empty falls
back to `transcript`).

The serializers
([`subtitle_serializer.dart`](../../lib/domain/subtitle/subtitle_serializer.dart))
are the write-side inverse of the subtitle parsers
([`subtitle_parser.dart`](../../lib/data/subtitle/subtitle_parser.dart)):
SRT writes 1-based indexed cues with `HH:MM:SS,mmm` timestamps, VTT writes a
`WEBVTT` header with `HH:MM:SS.mmm`. Cues with blank text or non-positive
duration are skipped, and cue text is trimmed with blank interior lines
dropped — the outputs round-trip through `SrtParser` / `VttParser` exactly for
that input. VTT cue text carrying inline `<…>` markup is written verbatim and
the VTT parser strips tags on read, so such cues are the one non-bit-exact
case. Pinned by
[`subtitle_serializer_test.dart`](../../test/data/subtitle/subtitle_serializer_test.dart)
(round trips), `download_transcript_format_dialog_test.dart`,
`download_transcript_test.dart`, and the `transcript_actions_test.dart`
entry-gating cases.

### Transcript repository shape

[`TranscriptRepository`](../../lib/features/transcript/data/transcript_repository.dart)
owns the transcript surface for a media target. Every public member is a
class method (virtual, overridable by test fakes); the YouTube internals are
the only part-file extensions, both private:

| Part file | Responsibility |
|-----------|----------------|
| [`transcript_repository_youtube_fetch.dart`](../../lib/features/transcript/data/transcript_repository_youtube_fetch.dart) | YouTube transcript fetch orchestration: worker cache lookup, InnerTube direct fallback, worker upload, post-fetch primary picker |
| [`transcript_repository_youtube_worker_cache.dart`](../../lib/features/transcript/data/transcript_repository_youtube_worker_cache.dart) | Worker cache-only API interaction (`GET /youtube/transcripts`, `POST /youtube/transcripts`) |

Interface notes:

- `resolveOnOpen` is the primary open-time entry. Its steps — primary selection
  ([`selectAndAssignPrimaryTranscript`](../../lib/features/transcript/data/transcript_primary_selector.dart),
  shared across open, delete, subtitle import, embedded extract, and YouTube
  finalization) and sidecar import (`_importSidecarSubtitles`) — are
  repository-owned. [`TranscriptFetchCtrl`](../../lib/features/transcript/application/transcript_fetch_controller.dart)
  checks `isCloudFetchSkippable` once in `_executeResolve` and delegates
  session language patching to `PlayerMetadataService.patchLanguageIfUnknown`
  when `detectedLanguage` arrives.
- YouTube post-fetch finalization shares one `_finalizeYoutubeTracks` helper
  in `transcript_repository_youtube_fetch.dart`, invoking the
  `backfillVideoLanguage` seam (wired in production by
  `transcriptRepositoryProvider` to
  `MediaLibraryRepository.patchVideoLanguageIfUnknown`, with a direct
  `MediaRegistry` + `snapshotUpsert` fallback for unit tests).
- Subtitle import (`importSubtitle`, `extractEmbeddedTracks`) and
  auto-translate track management (`ensureAutoTranslateTrack`,
  `updateAutoTranslateLineText`, `isAutoTranslateTrackStale`) are class
  methods alongside the rest of the surface.
- `updateAutoTranslateLineText` **buffers** the line in
  [`AutoTranslateWriteBuffer`](../../lib/features/transcript/data/auto_translate_write_buffer.dart)
  and flushes the row at most once per `kAutoTranslateFlushInterval` (1 s)
  window from the first buffered line (issue #810 D1) — one row rewrite per
  burst instead of one per line. Reads via `linesForRow` overlay the buffer,
  so controller and UI see the logical state immediately. `AutoTranslateCtrl`
  flushes the active repository on its own disposal (player screen unmount),
  while `TranscriptRepository.dispose()` (wired to
  `transcriptRepositoryProvider`'s `ref.onDispose`) cancels the debounce timer
  and performs a guarded final flush when a repository is swapped or disposed
  on sign-out (catching closed-database errors cleanly); a hard kill inside the
  window loses at most 1 s of translated text. A stale skeleton rebuild and
  `deleteTranscript` drop the buffer for that track via `clearTrack`.
- Reactive lines are repo-owned: `watchPrimaryLines(mediaId)` /
  `watchSecondaryLines(mediaId)` hide target-type resolution, the
  active-row-only fetch, the 16 KB isolate-preload threshold, and the
  merge/distinct of echo-session + transcript watches. The Riverpod
  providers in `transcript_lines_provider.dart` are thin wrappers and
  `autoDispose` families (issue #810 C2): decoded lines and their Drift
  watch streams are released once no widget watches the media, while the
  repository — and its `TranscriptTimelineCache` decode memo — survives for
  warm re-entry. That memo is an `L1Store` LRU bounded to 8 rows (issue
  #810 C1): a `(updatedAt, timelineJson character count)` revision mismatch on
  the same row id and explicit removal on row mutation are the only
  invalidations, and the least-recently-used decode is dropped on overflow.
  `allTranscriptsForMediaProvider` (the per-media track list behind the
  transport CC button and the subtitle picker) joined them as an
  `autoDispose` family in issue #818, so it no longer pins one tracks watch
  per media visited this session.
  The revision is sound because drift stores `updated_at` at whole-second
  granularity and `TranscriptDao.upsert`/`upsertAll` nudge a same-second
  consecutive write one second forward, so the pair changes on every
  content change (issue #810 D5; replaces the previous SHA-1-over-JSON
  identity, which hashed the full 1–10 MB timeline on every watch tick).
  The length half is a Unicode scalar count (`timelineJsonCharacterCount`),
  not `String.length`, so that it matches SQLite `length()`: the revision
  projections (`TranscriptDao.watchRevisionById` / `metaById`) compute it in
  SQL, and a UTF-16 code-unit count would miss the memo for every non-BMP
  timeline (emoji, astral CJK). The Dart-side count is a linear code-unit
  scan (a surrogate pair counts as one character, as SQLite's `length()`
  does) rather than a rune-by-rune walk, and the repository derives it once
  per row per revision tick, threading the revision through the preload and
  decode paths instead of re-deriving it at each step.
- Transcript watches are light: `TranscriptDao.watchSummariesForTarget`
  projects only track metadata + change-tick columns (`selectOnly`, no
  `timeline_json`), and the lines/tracks watchers refetch payloads
  themselves through the memoized codec path (issue #810 D2), so a write
  no longer re-copies every timeline blob of that media to the UI isolate.
- Timeline **encodes** are size-gated like decodes: every write site routes
  through `encodeTimelineJsonGated` (16 KB estimate threshold), which keeps
  small timelines inline and encodes large ones in a background isolate
  (issue #810 D4).
- Track writes have one home: `_upsertTranscriptTrack` (in
  [`transcript_repository_tracks.dart`](../../lib/features/transcript/data/transcript_repository_tracks.dart))
  encodes the lines, builds the row through `buildTranscriptRow`, upserts it
  and drops that row's decoded memo. The five write sites (ASR generation,
  subtitle import, auto-translate skeleton, YouTube direct fetch, YouTube
  worker cache) pass their divergent fields and keep their own id derivation
  (`enjoyTranscriptId` vs. the auto-translate pair id), label rule and
  post-write policy (primary assignment, worker upload). Read-your-writes
  holds on every path — the memo key is the row's `(updatedAt, jsonLength)`
  revision, which the DAO's same-second nudge changes on every write, and
  the helper's explicit eviction keeps that guarantee independent of the
  revision key.

### Caption fetcher shape

The direct InnerTube caption fetcher is split the same way (issue #1396). The
public API is unchanged — `YoutubeCaptionFetcher`, `CaptionTrack`,
`CaptionFetchResult`, `AllCaptionsResult`, `YoutubeCaptionFetchException`,
`YoutubeCaptionErrorStage`, and `resetLastSuccessfulCaptionProfile()` all stay
exported from
[`youtube_caption_fetcher.dart`](../../lib/features/transcript/data/youtube_caption_fetcher.dart),
which is now the library root. The split stays inside one Dart library
(`part` / `part of`), so the module-private sticky profile key
(`_lastSuccessfulCaptionProfileKey`) and the `_log` logger remain shared across
the parts and no importer or test file changed.

| File | Responsibility |
|------|----------------|
| [`youtube_caption_fetcher.dart`](../../lib/features/transcript/data/youtube_caption_fetcher.dart) | The library root: imports and `part` directives, the `_log` logger, the session-sticky profile state plus `resetLastSuccessfulCaptionProfile()`, the transport-failure classifier, and the `YoutubeCaptionFetcher` class shell — profile-chain policy, track fan-out, preference sort, failure aggregation. |
| [`youtube_caption_fetcher_errors.dart`](../../lib/features/transcript/data/youtube_caption_fetcher_errors.dart) | The typed failure taxonomy: `YoutubeCaptionErrorStage` (InnerTube `/player` vs. `timedtext` boundaries) and `YoutubeCaptionFetchException`. |
| [`youtube_caption_fetcher_models.dart`](../../lib/features/transcript/data/youtube_caption_fetcher_models.dart) | The value types describing tracks and fetch outcomes: `CaptionTrack`, `CaptionFetchResult`, `AllCaptionsResult`. |
| [`youtube_caption_fetcher_player.dart`](../../lib/features/transcript/data/youtube_caption_fetcher_player.dart) | InnerTube `/player` request construction, transport, playability gating, and track extraction (`_fetchPlayer`, `_extractCaptionTracks`). |
| [`youtube_caption_fetcher_track_selection.dart`](../../lib/features/transcript/data/youtube_caption_fetcher_track_selection.dart) | Manual-vs-auto preference and language-tag ranking (`_determineSource`, `_isBetterMatch`, `_preferredLanguageRank`). The `no` → `nb` alias behavior is unchanged. |
| [`youtube_caption_fetcher_timedtext.dart`](../../lib/features/transcript/data/youtube_caption_fetcher_timedtext.dart) | The `timedtext` transport and json3 parsing into `TranscriptLine`s (`_fetchCaptionTrack`). |

## Dictate lens (listening-focus) mode

The **Dictate** lens (`H`, or the third segment of the top bar's Listen · Echo · Dictate switch; canvas v30, ADR-0093 amendment R4) replaces every transcript cue body text with rounded **shape bars** sized from the hidden words' text boxes (measured once per line layout and cached) — no `ImageFilter.blur` anywhere in the player (ADR-0093 decision 6: cheaper to paint, same reveal rules) — so the learner can listen first, then peek to check. It is a **per-media player practice mode** (not a Settings preference), rendered via `TranscriptBlurText` ([`transcript_blur_text.dart`](../../lib/features/transcript/presentation/transcript_blur_text.dart)) inside `TranscriptLineTile`: only body text is wrapped — timestamps, recording badges, hover tints, the active-line rail and echo-card chrome are never hidden, while the cue text inside the echo card is — and toggle-off renders exactly as before (zero overhead). The same rules apply inside the echo region, including the active echo cue; the echo chrome and shadow-reading panel are not hidden. The mode is deliberately hearing-focused:

- The **active playback cue is never auto-revealed**. Every cue stays hidden during playback: `transcriptCueRevealProvider` ([`transcript_cue_reveal_provider.dart`](../../lib/features/transcript/application/transcript_cue_reveal_provider.dart)) explicitly does NOT read `transcriptPlaybackHighlightProvider`, and the widget OR (`!blurEnabled || _hover || providerRevealed`) treats the active cue exactly like every other cue; the transcript blur practice tests pin the rule.
- The only ways to see a cue's text while the Dictate lens is on are
  pointer hover (macOS, Windows) or a tap / press-and-hold that starts
  a hold (every platform).
- While the Dictate lens is on, the transcript list's off-screen pre-build
  window shrinks from 1400 px to 200 px (issue #810 G —
  `kTranscriptScrollCacheExtentPx` / `kTranscriptBlurPracticeCacheExtentPx`
  in `transcript_scrollable_list.dart`): a hidden cue still has to be
  measured and painted as shape bars, and pre-building a screenful of
  unreadable cues buys nothing. The reveal behavior is unchanged — revealed
  cues still drop their shapes individually.

### Toggle, hover, and tap-reveal

- The **toggle** is the **Dictate** segment of the top bar's
  Listen · Echo · Dictate switch (see the
  [player dock](player.md) and
  [Duet presentation](#presentation--the-listen-lens-duet-adr-0093)),
  and the `H` hotkey (`player.toggleBlurPractice`) fires the same action
  via `PlayerInteractions.toggleBlur()`. Entering Dictate also **arms (or
  reuses) a single-line Echo loop region on the active cue** — the loop is
  what hosts the dictation practice card and the looping transport
  behavior ([dictation.md](dictation.md)) — and leaving Dictate via `E`
  lands in Echo with that line looped (`toggleEcho`). There is **no** Hide-text switch in
  the CC display card and **no** blur button on the player dock — the
  Dictate lens owns the mode (ADR-0093 decision 6).
- On macOS and Windows, **hovering a cue unblurs it**; pointer-out
  re-blurs it within one frame. The hover state is owned by the tile
  widget itself so per-frame hover changes do not invalidate unrelated
  cues. This now applies to active and echo cues too — selectable tiles
  carry the same `MouseRegion` as plain cues.
- On every platform (including desktop as a fallback), **tapping a
  blurred cue starts a fixed 3-second hold** (`kTapRevealHoldSeconds`)
  that reveals it. For plain cues the tap also seeks playback to that
  cue; for selectable (active / echo) cues the tap reveals without
  seeking. During the hold the cue is unblurred; when the hold expires
  it re-blurs. Tapping a different cue replaces the hold (the prior cue
  re-blurs immediately, the new cue reveals). Hold duration is **not**
  user-configurable.
- **Press-and-holding a blurred cue starts the same 3-second hold
  without seeking** — the gesture the phone hint pill and dock readout
  advertise ("长按可显示" / "press and hold to show"). On plain cues the
  long-press reveals only (no seek); on selectable (active / echo) cues
  it matches the tap. The tile-level handler is a touch-gated
  `EnjoyPressable.onLongPress` (`isMobilePlatform` — desktop keeps
  click-to-seek semantics, where hover already peeks), and the shape
  bars' `GestureDetector` (`TranscriptBlurText`) carries the same
  reveal hold, so holding anywhere on a hidden cue works, including the
  hidden secondary (translation) line of a selectable cue. Under the
  Dictate lens the loop cues' text is replaced by the masked dictation
  band (`DictationBand`); long-pressing that band peeks the reference
  words for the same hold (see [dictation.md](dictation.md)).

### Persistence

Blur on/off is stored per target on `echo_sessions.blur_active`
(device-local, same row as echo practice fields — **not** synced to the
server profile):

- In-memory state: `transcriptBlurModeProvider`
  ([`transcript_blur_mode_provider.dart`](../../lib/features/transcript/application/transcript_blur_mode_provider.dart)).
- Written by [`PlaybackSessionPersister`](../../lib/features/player/application/playback_session_persister.dart)
  (debounced position ticks + immediate `writeNow` on toggle).
- Restored in [`player_open_coordinator.dart`](../../lib/features/player/application/player_open_coordinator.dart)
  when opening media; cleared with `deactivate()` in
  [`PlayerController.clear`](../../lib/features/player/application/player_controller.dart).

### The display panel

Wide windows open the picker as the Duet **Subtitles & display
popover**: a 384px raised card anchored under the top bar's Subtitles
chip (a PopupRoute, so the player surface parks per ADR-0066), sized to
its content. Narrower windows keep the bottom sheet. Since canvas v30
the panel holds only what you see and read:

- **Subtitles** — Primary and Translation rows; each opens its track list
  in place.
- **Display** — **Transcript type** (Book = Literata, the default; Clean =
  Geist; device flag `transcript.cleanTypeface`, applied by
  `TranscriptTypefaceScope` around the transcript list), **Highlight the
  spoken word** and **IPA under words** (gated as above; a disabled switch
  says what to add first), and a progress card while word timings
  generate (with Cancel) or after they fail (with retry).
- The transcript **actions** — add a subtitle file, use embedded subtitles,
  create / re-run the AI transcript, add word timings & IPA, refresh from
  cloud — live in the player's **⋯ More** menu on desktop; the wide panel
  ends with a hint pointing there. The phone has no More button, so the
  sheet lists the same actions at its foot. Both read one list,
  `watchTranscriptActions` (`transcript_actions.dart`).
- Hide text is no longer a switch here; it is the Dictate lens.

### Tests

Coverage lives under [`test/features/transcript/`](../../test/features/transcript/) and [`test/features/player/`](../../test/features/player/):

- `transcript_blur_mode_provider_test.dart` — activate / deactivate / toggle / restoreFromSession; `transcript_blur_session_persist_test.dart` — `blur_active` written via `PlaybackSessionPersister.writeNow` and restored on open.
- `player_top_bar_test.dart` — **Listen · Echo · Dictate** segments; tapping **Dictate** (`player-lens-dictate`) selects the lens. `player_interactions_class_test.dart` — `toggleBlur()` activates/deactivates, and not when there are no lines; `transcript_display_gating_test.dart` — CC display card has **no** Hide-text switch.
- `transcript_blur_hover_test.dart` — enter reveals, exit re-blurs, toggle-off bypass; `transcript_blur_selectable_reveal_test.dart` — active/echo cues reveal on hover/tap like plain cues.
- `transcript_blur_hold_test.dart` — tap seeks + reveals; long-press reveals without seeking (incl. selectable shapes); expiry re-blurs; second tap replaces the hold; toggle-off bypass.
- `transcript_blur_active_line_stays_blurred_test.dart` — active cue never auto-reveals across indices (karaoke unchanged; IPA must not leak phone labels through an unrevealed cue); `transcript_blur_long_list_perf_test.dart` — 10 000-line smoke, unrevealed shape-bar tiles render and scrolling throws no exception.

## Presentation — the Listen lens (Duet, ADR-0093)

Each cue is a flat row on the ground. On desktop a 44px gutter (36px in
the video column) holds a mono 11px timestamp (right-aligned) and, when
the line has takes, a you practiced dot; on phones the gutter is an 8px
practiced-dot column and the active cue's time sits above its text in
original-ink. The text column carries the Literata line (17 desktop /
15 video / 16 phone; the active cue 21 / 17 / 20 at weight 500) with the
Geist secondary translation (13.5, active 14.5; 12.5 / 13.5 in the video
column and on phones) under it — no plate, no rail, no accent wash.
Every size lives in
[`TranscriptLensMetrics`](../../lib/core/transcript/transcript_lens_metrics.dart),
resolved per surface (desktop, video column via
`TranscriptVideoColumnScope`, phone). Inactive cues read ink3 and brighten to ink on hover. The karaoke
word paints as an **original-blue underline** on the spoken word (plain
markup path and aligned-words path alike). The recording-count badge is
replaced by the gutter dot; the count stays in the accessibility label.

The gutter timestamp shares the first text line's alphabetic baseline
(the row aligns on baseline whenever the time is in the gutter), and the
active cue's time takes original-ink. The practiced dot hangs below the
timestamp out of layout flow, so a line with takes is exactly as tall as
one without. With the IPA overlay on, each word is a column whose IPA
label starts at the word's left edge (1px inset, never centred), words
sit 0.26em apart, and wrapped rows are 8px apart (10px in the Echo loop),
matching the `Main` board. Emphasized words keep the line's weight 500
rather than a separate bold. Echo lens rows (the faded context around the
loop) never show the IPA overlay.

## Karaoke highlight

Transport navigation uses a different rule from highlighting. On ordered tracks, `indexOfActiveLine` searches the running maximum of cue end times to find the earliest cue still playing, even under many overlapping cues. In a gap it uses the last cue that started.

The "what is highlighted right now" question has a single owner:
[`transcriptPlaybackHighlightProvider`](../../lib/features/transcript/application/transcript_playback_highlight_provider.dart)
returns a record of `({int cueIndex, int? wordIndex})` per media id:

- `cueIndex` — the echo-aware active cue (`-1` when there are no lines),
  quantized on the 400 ms display position bucket.
- `wordIndex` — the karaoke current-word index on that cue, or `null`
  when karaoke is off / still loading, `karaokeSwitchEnabled` is false
  (no timed words on owned media), the cue is out of range, or the
  position is in a word gap. This is gated by the
  `transcript.karaokeHighlight` setting **and** display readiness
  ([ADR-0074](../decisions/0074-karaoke-word-highlight.md),
  [ADR-0078](../decisions/0078-on-demand-transcript-enrichment.md)).

The 50 ms karaoke position stream is watched **only after** the karaoke
gate passes, so karaoke-off transcripts never subscribe to the word tick
stream. Consumers that only need the cue index must use
`.select((h) => h.cueIndex)` on the watch / `ref.listen` (and plain
`.cueIndex` on reads) so they are not rebuilt on the 50 ms word ticks;
only the active transcript tile watches the full record (for the
in-place word paint). The separate `karaokeWordIndexProvider` /
`activeCueWordIndexProvider` providers were folded into this one (the
latter was an orphan with no call sites). Provider tests live in
[`transcript_playback_highlight_provider_test.dart`](../../test/features/transcript/application/transcript_playback_highlight_provider_test.dart).

## Familiar-form IPA derivation

[`wordIpaSpelling`](../../lib/domain/subtitle/transcript_word_ipa.dart) turns a word's stored phone labels into the familiar teaching form the IPA overlay paints. The result depends only on `TranscriptWord.phones`, so it is memoized per word instance in an `Expando` (weak keys — an entry dies with the word, no eviction policy needed), taking the repeated derivation out of the per-cue-change list and the `transcriptDisplayReadiness` scan (which also stops once `hasPhones` and `hasTimedWords` are both known, as both flags are monotone). Invariant: `phones` is never mutated after construction (`TranscriptWord` is `@immutable`; every producer builds a fresh list).

## Auto-translate source key

[`autoTranslateSourceKey`](../../lib/features/transcript/domain/auto_translate.dart) hashes the normalized primary cue text together with the language pair into the `sourceKey` fingerprint every AI cue stores, so an edited primary text soft-invalidates that line. Because the list re-derives it for every visible row on every rebuild while auto-translate is active, the expected key is memoized per primary line instance in an `Expando` (weak keys — an entry dies with the line, no eviction policy needed). Invariant: a `TranscriptLine`'s `text` is never mutated after construction (`@immutable`, and the normalized text and language base tags are pure functions of it). The memo records the language pair it was derived for and re-derives when the pair changes, so a target-language switch costs one derivation per line rather than one per rebuild.

## Cue identity

[`cueIdFor`](../../lib/features/transcript/domain/transcript_blur.dart) is the single source of truth for which `TranscriptLine` maps to which blur-reveal provider entry: it strips inline markup, trims the text, and hashes the result with the line's start and end. Every tile derives that id for the provider key, the reveal check and each tap-reveal hold — and the active tile rebuilds at word-boundary rate during karaoke — so the id is memoized per line instance in an `Expando` (weak keys — an entry dies with the line, no eviction policy needed), avoiding repeated trim / FNV-1a walk / stringify on the UI isolate (the markup parse itself was already cached by content). Invariant: `text`, `startMs` and `durationMs` are never mutated (`TranscriptLine` is `@immutable`), so a cached id stays valid; keyed by instance identity, two value-equal lines keep separate entries yet derive the same id.

## Recording overlap counts

[`countRecordingsPerLineIndex`](../../lib/features/transcript/domain/transcript_recording_counts.dart)
answers "how many shadow-reading takes overlap this cue?" for every cue of a
media. The counts feed the recording badge on each transcript row and the
practice-poster stats, and the whole set is recomputed whenever the transcript
lines or the recordings change.

The overlap rule is `max(startA, startB) < min(endA, endB)`. Applying it by
scanning every recording for every cue costs `lines × recordings`. Instead the
recording windows are projected onto two sorted lists — their start times and
their end times — and each cue is resolved with two binary searches. A cue
overlaps exactly the recordings that started before the cue ends, minus the
ones that ended at or before the cue starts. Those two sets are nested (a
recording that ended at or before the cue started also started before the cue
ends), so their difference is the overlap count and the two sorted projections
are enough to answer every cue.

A non-positive-length window never overlaps: a recording with zero/negative duration contributes no window, and a cue with zero/negative duration has no count.

## Echo card tile reuse

[`EchoRegionMergedCard`](../../lib/features/transcript/presentation/transcript_echo_region_merged_card.dart) is one item of the virtualized transcript list, so every list rebuild rebuilds it. The card keeps one cached tile per line and reuses the **same widget instance** when that line's inputs are unchanged, so Flutter's identical-widget short-circuit skips the line's whole subtree: a cue change over a 300-line loop rebuilds 2 tiles (the outgoing and incoming active cue) instead of 300 (~120 ms → ~15 ms per cue change; a typical few-line loop was already free).

A cached tile is reused only while its inputs record is unchanged: the line,
`isActive`, the resolved secondary text, `canRetranslate`,
`wavyWordIndexes`, the recording count, and the loop font size. The card
drops the whole cache when the transcript `lines` list identity changes, the
`mediaId` changes, or the echo range moves.

The invariant the cache relies on: a line's inputs fully determine how its
tile renders, and the card never serves a tile built against a superseded
transcript. Provider-driven rebuilds inside a tile (karaoke highlight, blur,
tap-reveal) and inherited-driven rebuilds (theme, locale, media query) are
unaffected — a tile subscribes to those itself, so the short-circuit only
prunes parent-driven rebuilds.

Auto-translate request scheduling stays per line per build, exactly as
before: the policy depends on controller state read at build time, and the
controller dedupes in-flight requests and pumps its own queue.

`reuseUnchangedTiles: false` rebuilds every tile on every build — the
pre-optimization path — so the microbenchmark in
[`transcript_echo_region_card_rebuild_perf_test.dart`](../../test/features/transcript/transcript_echo_region_card_rebuild_perf_test.dart)
can measure both sides in one process.

### Playback position ticks

The card does **not** subscribe to `displayPositionProvider`.
[`EchoRegionDictationBand`](../../lib/features/transcript/presentation/transcript_echo_region_dictation.dart)
owns that watch in blur (dictation) mode and feeds `currentPlaybackMs` into
`DictationBand`, so a position tick rebuilds only the band subtree — the
masked word blocks and their active-word highlight. Before the split the card
watched the position itself and rebuilt the whole echo card, including the
tile-cache lookup and the entire tile list, on every tick even outside blur
mode. The loop label reads dictation status through a narrow `.select`, not a
full session watch, for the same reason.

The contract has two halves: a tick must not rebuild the card or any cached
line tile, and it must move the band's active word. Moving the watch back into
the card restores a per-tick rebuild of a potentially 300-line loop; dropping
it from the band pins `currentPlaybackMs` at 0, which disables played-word
dimming and the active-word highlight. The regression test
[`transcript_echo_region_dictation_position_tick_test.dart`](../../test/features/transcript/transcript_echo_region_dictation_position_tick_test.dart)
pins both halves — it pushes two ticks in blur mode and asserts that the card's
loop-brackets painter identity (the card constructs a fresh painter on every
build) and `transcriptTileBuildCount` stay unchanged, while
`DictationBand.currentPlaybackMs` and the highlighted word index advance.

## Alignment engine (Craft save + on-demand enrich)

`packages/forced_alignment` maps known text + 16 kHz extractable PCM to
word/phone timings (Echogarden-shaped result, flatten adapter for enjoy-web
`WordTiming` / `PhoneTiming`). Production success requires a same-language
**spoken** eSpeak-NG reference (waveform + word/phone events), not a
duration-model tone stand-in. Missing voice → `spokenReferenceUnavailable`.
**Craft save** is the automatic product caller ([ADR-0073](../decisions/0073-craft-timeline-enrichment.md) /
[ADR-0076](../decisions/0076-stacked-ipa-player-controls.md)):
every real (non-dedupe) Craft write attempts `alignSegments` and may attach
nested spans onto spec 030 lines. **On-demand enrich** ([ADR-0078](../decisions/0078-on-demand-transcript-enrichment.md))
is the CC-sheet button: owned media (local file **or** the learner’s cloud
`mediaUrl`) extracts 16 kHz mono PCM via
[`pcm16k_mono.dart`](../../lib/data/audio/pcm16k_mono.dart) (**FFmpegKit** on
Android/iOS/macOS; CLI `ffmpeg` on Windows and Linux, including a binary next
to the Linux app/AppImage). Cloud HTTP(S) URLs are first downloaded with Dart
[`http`](../../lib/data/audio/http_media_download.dart) so FFmpeg only sees a
local file on every platform. While a long file runs per-cue extract + `align()`,
the enrich tile shows **cue N of M** plus a determinate bar and stays tappable
to cancel. YouTube phonemizes
caption text (untimed words + IPA labels, no demux). Karaoke highlight
([ADR-0074](../decisions/0074-karaoke-word-highlight.md))
and IPA display ([ADR-0076](../decisions/0076-stacked-ipa-player-controls.md))
only **read** stored spans when their player transcript toggles are on **and**
capability gating allows it; they do not run alignment on open/play/seek.
Learners never hear the spoken reference. Import / YouTube / ASR remain
line-only writers until enrich. macOS embeds `libespeak-ng.dylib` and iOS
embeds `eSpeakNG.framework` plus the trimmed voice data (see
[packaging.md](../packaging.md#espeak-ng-alignment-reference)). Android
extracts the same tree from Flutter assets and must include `espeak-ng-data/lang/`
(Flutter does not recurse directory assets) or `espeak_SetVoiceByName`
fails; a missing lib on other packaged hosts still fail-closes. See
[ADR-0071](../decisions/0071-on-device-alignment-engine.md)
and [ADR-0072](../decisions/0072-spoken-alignment-reference.md).

The Craft save hook and the on-demand enrich run **one** alignment pipeline
([`align_lines_to_pcm.dart`](../../lib/data/subtitle/align_lines_to_pcm.dart)):
decode 16 kHz mono PCM → align one segment per line (segment id = line index)
→ attach the word/phone spans back onto the lines → validate that the line
count did not change. Only the failure vocabulary differs — Craft fails closed
and keeps today’s line timings, the CC-sheet enrich reports a typed reason
(`audioUnavailable` / `internal` / the engine’s failure reason / `cancelled` /
`line count changed`). The long-file path stays **per-cue** (extract + `align()`
against a padded window) because it aligns one cue at a time rather than the
whole file; it keeps its own segment assembly.

The on-demand enrich is split into focused modules under
[`lib/features/transcript/application/`](../../lib/features/transcript/application/).
The public API is unchanged: `TranscriptEnricher`, `transcriptEnricherProvider`,
`TranscriptEnrichmentController`, and every state / outcome type stay exported
from
[`transcript_enrichment_controller.dart`](../../lib/features/transcript/application/transcript_enrichment_controller.dart),
so the CC sheet, the player's ⋯ More menu, and the enrichment tests import
them from the same path as before.

| File | Responsibility |
|------|----------------|
| [`transcript_enrichment_state.dart`](../../lib/features/transcript/application/transcript_enrichment_state.dart) | The enrich run's vocabulary: `TranscriptEnrichmentPhase`, `TranscriptEnrichmentState`, the `EnrichProgressFn` / `ReplaceTimelineFn` typedefs, the public `TranscriptEnrichmentOutcome` (`Ok` / `Err`), and the shared `EnrichAttachment` result both engines return. No I/O. |
| [`transcript_owned_alignment.dart`](../../lib/features/transcript/application/transcript_owned_alignment.dart) | The owned-media engine: `alignOwnedMedia` runs the whole-file strategy for clips up to `kMaxWholeClipSeconds` and the per-cue windowed strategy for longer ones, and returns the attached lines or a typed rejection reason. It does not persist. |
| [`transcript_enricher_phonemize.dart`](../../lib/features/transcript/application/transcript_enricher_phonemize.dart) | The YouTube engine: `phonemizeTranscriptLines` phonemizes the cue text and attaches the IPA labels. It does not persist. |
| [`transcript_enricher.dart`](../../lib/features/transcript/application/transcript_enricher.dart) | `TranscriptEnricher` — the worker: it maps the language, downloads remote media, picks the engine, and persists through the `_persistIfChanged` guard. |
| [`transcript_enrichment_controller.dart`](../../lib/features/transcript/application/transcript_enrichment_controller.dart) | The Riverpod surface: the `transcriptEnricher` provider and the `TranscriptEnrichmentController` notifier. |

The dependency direction stays one-way: `state` ← `owned_alignment` /
`enricher_phonemize` ← `enricher` ← `enrichment_controller`. Nothing imports
the controller back.

One asymmetry is deliberate: the YouTube path wraps its persist in a `try`
that reports `internal`, while the owned path lets a persist failure
propagate. Do not "fix" that by moving the guard — the two paths fail
differently on purpose.

## Transcript editor (⋯ More → Edit transcript)

The player's ⋯ More menu and the phone Subtitles & display sheet list
**Edit transcript** as the first row of the Transcript section (v30 `Main`
board) whenever at least one transcript track exists for the media
(`allTranscriptsForMediaProvider`). The entry is `transcript-action-edit` in
[`transcript_actions.dart`](../../lib/features/transcript/presentation/transcript_actions.dart);
both surfaces render the same `watchTranscriptActions` list.

Choosing it pushes `/player/:mediaId/edit-transcript`
([`TranscriptEditorScreen`](../../lib/features/transcript/presentation/transcript_editor_screen.dart)),
a child of the player route: the player stays mounted underneath, so playback
keeps running (the transport stays in the dock) and the leave-player teardown
does not fire. The editor loads the active primary transcript row (falling
back to the first track when no session is active) and lays each cue out as a
paper card with the line text plus **Start (seconds)** / **Duration
(seconds)** fields.

Save goes through `TranscriptRepository.replaceTimeline` (`transcriptDao.upsert`
plus timeline-cache invalidation), so the same-second revision nudge and the
`(updated_at, jsonLength)` decode-memo key keep working and the player's
transcript watches re-emit the edited lines live. Rules:

- Timing fields accept decimal seconds (`1.25` ⇒ 1250 ms); malformed input
  never reaches the field (the formatter rejects the edit as typed) and a
  blank / unparseable value still blocks the save with a notice, writing
  nothing.
- Leaving the editor with unsaved edits (back button or system back) asks
  for confirmation before discarding; a successful save pops without the
  prompt.
- A cue's nested word timings survive only while its text is unchanged; once
  the text changes they no longer match and are dropped
  (`editedTranscriptLine` in
  [`transcript_line_editing.dart`](../../lib/features/transcript/domain/transcript_line_editing.dart)),
  so karaoke / IPA falls back to line-level display instead of highlighting
  stale words.
- Saving marks the row `syncStatus: 'local'`, the normal sync upload path.

Scope: the editor edits existing cues only — no add / delete / reorder of
lines and no secondary (translation) track editing.

## Highlights (v2 contiguous groups)

When a transcript has lines, the player top bar offers a **`★` Highlights** filter toggle that works in Listen, Echo, and Dictate modes. Turning it on requests `POST /api/v1/ai/media_highlights` with `version: "v2"` (capped at 1,500 lines and 512 KiB) via [`MediaHighlightsApi`](../../lib/data/api/services/ai/media_highlights_api.dart) and parses contiguous non-overlapping 1–5 line `MediaHighlightSegment` entries (`id`, `start_cue_index`, `end_cue_index`, `start_ms`, `end_ms`, `reusable_chunk`, `note`), grounded against the current transcript length.

- **In-place filtering (no separate card view):** The standalone Highlights card view, batch cycling (`BATCH_SIZE = 3`), multi-select clip export, and inline **Say it my way** remix sheet are retired; the contextual Craft entry stays under **⋯ More**. With `★` off, all transcript lines render normally with a subtle `★` beside timestamps of highlighted cues. With `★` on, the same transcript list filters to highlight segments only: inactive multi-line groups connect with a subtle start-edge hairline, the active Listen/Dictate group sits on a borderless paper card with a `2.5px` voice accent bar, and the active Echo group wraps the full segment in violet corner brackets.
- **Collapsible `i` note:** When the active segment carries `reusable_chunk` or `note`, the card header shows `k / M` and an `i` toggle (collapsed by default with zero extra height). Switching groups resets the note to collapsed. No `difficulty` tag is shown.
- **Snap, locked Echo, and navigation:** Turning `★` on selects the segment enclosing the active cue (or Echo start), else snaps to the nearest upcoming segment (or the last segment past the end); turning it off keeps position at `segment.startCueIndex` (and in Echo preserves `start..end` while unlocking expansion). While `★` is on, `+ prev / + next` (`EchoLoopEdgeRow`) and shrink (`−`) controls are hidden and `expand/shrinkEcho*` actions no-op so hotkeys cannot bypass the locked segment. `prevLine` / `nextLine` step strictly between highlight groups with disabled boundary states in `PlayerDock`, and `replayLine` restarts the active segment.
- **Listen gap-skipping and scrubber bands:** [`HighlightGapSkipper`](../../lib/features/player/application/highlight_gap_skipper.dart) advances Listen playback directly to the next segment when crossing `currentSegment.endSeconds` and pauses cleanly after the last segment ends, without interfering with manual seeks or Echo mode. Loaded segments populate `RulerGeometry.highlightSpans` so the 3px scrubber renders faint `original` highlight bands.
- **Sign-in and loading:** Unauthenticated taps surface a sign-in notice without replacing the transcript, and in-flight requests show a compact spinner on the `★` button.

## Network proxy

The YouTube Tier 1 (worker cache) and Tier 2 (direct InnerTube) fetches run on `dart:io` and follow the OS system proxy on desktop ([network-proxy.md](network-proxy.md), ADR-0103); behind a system-proxy VPN they no longer bypass the tunnel. Transport-level failures append a `Hint:` naming the proxy mode.

## Future

- Multiple languages and cue add / delete / reorder beyond the editor's existing-cues scope — parity with web `TranscriptDisplay`. Export has shipped (see [Download transcript](#download-transcript-srt--vtt-export)).
