# Pronunciation checkup

Secondary push route (`/pronunciation`) for targeted phoneme practice and before/after checkups.

## Behavior

- **Entry points**
  - Static entry card (`SpeechDnaProfileEntryCard`) on the Profile screen.
  - Conditional entry card (`SpeechDnaHomeEntryCard`) on signed-in Home. Shown calmly when the API reports `status == "ready"` or when an active round exists; hidden on `insufficient_sample`, loading, signed-out, or fetch errors.
  - `/pronunciation` is a secondary push route and does not appear in the primary navigation bar or rail.
- **States**
  - **Insufficient sample**: displays a calm progress indicator (`current_samples / required_samples`) and a single button to return to practice.
  - **Focus overview**: shows the target phoneme, optional IPA hint, rolling EWMA score, sample count, and weak words with inline audio replay.
  - **3-drill round**: highlights `target_words` inside each sentence, displays optional coaching `tip`, and persists drill completion via `PATCH /api/v1/mine/speech_dna/rounds/:id` while preserving each drill's original `index`.
  - **Unseen check & completion**: displays `retest_sentence` with an optional 0–100 score input and completion action. Once `status == "completed"`, the retry/completion controls are hidden and the round displays its before/after scores, delta badge, and audio replay.
  - **Save to Craft**: optional quiet button on the retest sentence that saves explicitly on tap via `speechDnaCraftSaverProvider`. Nothing is auto-saved to Craft or Library.
  - **History**: chronological before/after list showing target phoneme, date, baseline and retest scores, signed delta badge, and audio replay buttons.
- **Audio replay**
  - `SpeechDnaAudioCache` downloads remote recording URLs to a temporary cache directory (`speech_dna_audio`) and hands the local file path to the shared `recordingPreviewPlayerProvider` (`RecordingPreviewPlayback`). No extra `media_kit` `Player` is constructed.
- **Copy posture**
  - Minimalist Duet presentation with no consent popups, lock badges, or cache management banners.

## Code map

| Layer | Path |
| --- | --- |
| REST API | [`lib/data/api/services/speech_dna_api.dart`](../../lib/data/api/services/speech_dna_api.dart), wired in [`api_providers.dart`](../../lib/data/api/services/api_providers.dart) |
| Domain | [`lib/features/speech_dna/domain/`](../../lib/features/speech_dna/domain/) (`speech_dna_models.dart`, `speech_dna_text_highlight.dart`) |
| Application | [`lib/features/speech_dna/application/`](../../lib/features/speech_dna/application/) (`speech_dna_providers.dart`, `speech_dna_audio_preview.dart`) |
| Presentation | [`lib/features/speech_dna/presentation/`](../../lib/features/speech_dna/presentation/) (`pronunciation_checkup_screen.dart` and `widgets/`) |
| Routing | [`kPronunciationRoutePath`](../../lib/core/routing/route_paths.dart) registered in [`app_router_routes.dart`](../../lib/core/routing/app_router_routes.dart) |
| Tests | [`test/features/speech_dna/`](../../test/features/speech_dna/), [`test/features/library/home_screen_test.dart`](../../test/features/library/home_screen_test.dart), [`test/features/auth/presentation/profile_screen_test.dart`](../../test/features/auth/presentation/profile_screen_test.dart) |

## Wire contract

Uses `apiClientProvider`, which converts Dart camelCase keys to wire snake_case keys and back:

- `GET /api/v1/mine/speech_dna?language=<bcp47>`
- `POST /api/v1/mine/speech_dna/rounds` with `{ "language": "<bcp47>" }`
- `PATCH /api/v1/mine/speech_dna/rounds/:id` with `{ "drills_json"?: [{ "index": <int>, "completed": <bool>, "score"?: <num> }], "retest_score"?: <num>, "retest_recording_id"?: "<id>", "status"?: "completed" }`
- `POST /api/v1/mine/speech_dna/ingest` with `{ "language": "<bcp47>", "items": [{ "phoneme": "<p>", "word": "<w>", "score": <num> }] }`

## Verification

- `flutter test --no-pub test/features/speech_dna/`
- `flutter test --no-pub test/features/library/home_screen_test.dart test/features/auth/presentation/profile_screen_test.dart`
- `flutter test --no-pub test/architecture/`
