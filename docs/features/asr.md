# Feature: ASR transcript generation

Local audio and video can generate a time-aligned `source: ai` transcript from
the transcript empty state or the subtitle picker. The UI uses the existing
`AsrService` provider routing: Enjoy uses the worker, while BYOK routes to
Azure Speech or an OpenAI-compatible Whisper endpoint.

## Flow

`launchAsrGeneration` accepts only local library files. For media at or above
**15 minutes (900 seconds)**, a Credit-oriented confirm dialog is shown first.
Video extracts a temporary 16 kHz mono WAV through FFmpeg; audio files are read
directly. Recognition is delegated to `AsrGenerationController`.

### Enjoy path routing

The controller includes known media duration in `AsrRequest.durationSeconds`.
On the Enjoy capability:

| Duration | Path |
|---|---|
| **&lt; 900s** | Sync `multipart/form-data` Whisper short-clip (`POST /audio/transcriptions`) |
| **≥ 900s** | Upload audio to Worker (`PUT /audio/media/:media_reference`), JSON submit long-form job, poll `GET /audio/transcriptions/:job_id` until terminal (Deepgram behind the Worker) |

Long-form attempts store an idempotency key (and job id after accept) so
transport retries and app restarts can reattach without double-billing. Cancel
stops client waiting; a later Generate starts a new attempt key after terminal
failure or cancel.

**Progress reporting**: During audio extraction (FFmpeg WAV conversion on short
jobs; file read on long-form upload), the controller surfaces a `[0, 1]`
progress value via `AsrGenerationJob.progress`. The presentation layer uses this
to show a determinate progress indicator during extraction and upload phases,
replacing the previous indeterminate spinner. Long-form upload/poll phases keep
the UI interactive — see `AsrAudioExtractor.onProgress` and
`AsrGenerationController` progress wiring.

Whisper-compatible and long-form language fields normalize the user-selected
BCP-47 tag (e.g. `en-US`) to the base subtag (`en`) before sending. Omitting
language selects Worker multilingual mode for long-form.

The controller converts the `AsrResult` through `buildAsrTranscriptLines`,
persists through `TranscriptRepository.upsertAsrGeneratedTrack`, and makes it
primary.

#### Timeline construction

`buildAsrTranscriptLines` is a deterministic pure function (`minLineDurationMs`
800 / `maxLineDurationMs` 6000 / `maxLineChars` 140) with three input paths:

1. **Word-level** — when the provider returns word timings, consecutive words
   group into a line until a sentence terminator (`.` `?` `!` `。` `？` `！`),
   a long pause (> 350 ms between words), or the duration/char caps is hit.
2. **Segment-level** — when only segment start/end timings exist, adjacent
   short segments coalesce until `minLineDurationMs`, a sentence terminator,
   or `maxLineDurationMs`.
3. **Plain-text fallback** — when the provider returns text with no timings
   (e.g. BYOK OpenAI Whisper text-only responses), the full text is distributed
   evenly across the media duration, one line per sentence terminator or
   `maxLineChars`.

Empty input returns no lines: the controller surfaces a localized "no speech
detected" message and does not persist a track. Determinism lets unit tests pin
the output and re-generation of the same input produce an identical row.

### BYOK

BYOK Azure Speech / OpenAI Whisper is unchanged and never uses Enjoy Deepgram
long-form billing.

Re-generation uses the deterministic `enjoyTranscriptId` for
`(targetType, mediaId, language, source: ai)`, so it updates one row in place.
The previous track stays available until the replacement succeeds. If ASR
returns a detected language, both the generated track and the media row use it.

## Failure handling and performance

`AsrAudioExtractionException` carries one of `ffmpegUnavailable`,
`noAudioTrack`, `ffmpegFailed`, `fileTooLarge`, or `unsupportedSource`. The
presentation boundary maps those reasons, provider setup failures, credit
failures (including long-form preflight/settlement), provider timeout/retryable
failures, unsupported media, network failures, and no-speech results to
localized notices; raw exceptions are not displayed.

**Provider rejections are classified by status, never as "network"**
(`asrProviderFailureMessageKey`): the AI seam collapses every HTTP status except
401 / 402 into a `NetworkFailure` that carries the status code, so the ASR
surface reads that status instead of assuming a broken connection. A failure
with no response at all (socket, TLS, timeout) keeps the "check your
connection" copy; `413` reuses the file-too-large notice; `429` asks the user to
wait; `5xx` reports a temporarily unavailable service; other `4xx` stay
generic; a revoked Enjoy session asks for a new sign-in; and a BYOK provider
`402` shows that provider's billing copy instead of the Enjoy upsell. A `401`
from the user's own provider is *not* an Enjoy session problem — the seam keeps
the origin (`AuthFailure.byokProvider`, `code: invalidCredentials`) so ASR asks
the user to check the key in **Settings → AI Providers** instead of telling them
to sign in again, which could never fix a rejected key. The analytics `reason`
follows the same split (`server` for `429` / `5xx`, `auth` for an Enjoy session
or credential failure, `local` for `413` and for a BYOK credential rejection),
so a server answer is never counted as a connection failure.

**Credits exhaustion (spec 045)**: a credits rejection keeps the
`asrErrorCreditsExhausted` lead-in and carries the parsed worker envelope on
the job (`AsrGenerationJob.creditsFailure`), so the launcher snackbar shows the
numbered message (required vs. remaining, reset time) with the
**View plans & packages** action → `/subscription` when the envelope is
present. The media item and its state are untouched — Generate can be re-run
after purchasing.

Video extraction runs through FFmpegKit on mobile/macOS and an isolate-backed
`Process.run` on Windows. Both go through the one shared runner
([`ffmpeg_argv_runner.dart`](../../lib/data/files/ffmpeg_argv_runner.dart)),
which owns the CLI-vs-FFmpegKit dispatch, so FFmpeg availability is decided in
one place. Temporary WAV files are deleted after bytes have been
read. Short-clip budget remains ~60 seconds for a five-minute desktop file.
Long-form jobs are asynchronous; upload/poll phases keep the UI interactive.

## Empty-state presentation (Duet, ADR-0093)

The no-transcript state renders left-aligned: a `TRANSCRIPT` overline,
a Literata 38 title, copy in ink2, and the AI / extract / import actions
as paper option rows with 44px icon tiles. The onboarding anchors and
busy states are unchanged.
