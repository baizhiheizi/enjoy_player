# AI capabilities (Enjoy worker + BYOK)

Enjoy Player calls the Enjoy / worker HTTP surface for cloud-backed AI, and supports **Bring Your Own Key (BYOK)** per modality so learners can use their own LLM and speech credentials. See [ADR-0033](../decisions/0033-byok-ai-provider-settings.md).

## Implemented (Enjoy provider)

| Modality | Worker route | Flutter entry |
|----------|----------------|---------------|
| ASR | `POST /audio/transcriptions` | `asrServiceProvider` → `AsrCapability` |
| LLM / chat | `POST /chat/completions` | `chatServiceProvider` → `LlmCapability` |
| Translation | `POST /translations` | `translationServiceProvider` → `TranslationCapability` |
| Contextual translation | `POST /chat/completions` (learner markdown) | `contextualTranslationServiceProvider` → `ContextualTranslationCapability` → `LlmCapability` |
| Dictionary | `POST /dictionary/query` | `dictionaryServiceProvider` → `DictionaryCapability` |
| Azure token | `POST /azure/tokens` | `azureTokenApiProvider` + `azureTokenCacheProvider` (9 min TTL) |
| Pronunciation assessment | `POST /azure/tokens` + **native Azure Speech SDK** | `assessmentServiceProvider` → `EnjoyAssessmentCapability` → [`packages/azure_speech`](../../packages/azure_speech/) |
| YouTube transcripts (cache lookup + upload) | `GET` / `POST /youtube/transcripts` | `YoutubeTranscriptsApi` → `TranscriptRepository._fetchWorkerCachedTranscript` (lookup) — see [transcript.md § YouTube (Worker)](transcript.md) |

### Native pronunciation plugin

- **Package**: [`packages/azure_speech/README.md`](../../packages/azure_speech/README.md) (Speech SDK wrapper; assessment, transcribe, synthesize)
- **Capability**: [`lib/features/ai/data/enjoy/enjoy_assessment_capability.dart`](../../lib/features/ai/data/enjoy/enjoy_assessment_capability.dart) (token cache + WAV path or temp file from bytes). Before calling the SDK, recordings are re-encoded via **FFmpeg** to **16 kHz mono 16-bit PCM WAV** ([`azure_assessment_wav_normalizer.dart`](../../lib/features/ai/data/azure_assessment_wav_normalizer.dart)) so legacy float / odd-RIFF WAVs do not trigger Azure **SPXERR_UNEXPECTED_EOF**. The normalizer uses an **`aresample` + `aformat` filter graph** for reliable Windows decodes, rejects silent FFmpeg output via a peak/RMS scan ([`wav_signal_peak.dart`](../../lib/core/audio/wav_signal_peak.dart)), and the capability falls back to assessing the original recording if the normalized run comes back blank. The invocation goes through the one shared runner ([`ffmpeg_argv_runner.dart`](../../lib/data/files/ffmpeg_argv_runner.dart)), which owns the CLI-vs-FFmpegKit dispatch; the input peak scan shares the encode's worker isolate on the CLI backend and keeps its own isolate on FFmpegKit, so the assessment path pays for one isolate spawn either way.
- **Language codes**: [`lib/features/ai/data/azure_language_mapper.dart`](../../lib/features/ai/data/azure_language_mapper.dart) maps short / transcript codes to Azure locales (aligned with the browser extension mapper).
- **Persistence**: `assessment_json` stores the **decoded native SDK JSON** (PascalCase keys from `SpeechServiceResponse_JsonResult`), not `AzurePronunciationAssessmentResult.toJson()`, so `jsonEncode` round-trips correctly when reopening the assessment dialog.
- **Observability**: Logger `ai.enjoy.assessment` logs recognition status, aggregate scores, word/omission counts, and audio metadata (file name, byte size, whether FFmpeg normalization ran). All-zero aggregate scores emit a **warning** (often silent or mismatched audio vs reference, skipped normalization, or locale mismatch).

Assessment requires the native Azure Speech SDK (see [echo-mode](echo-mode.md)). **Shadow reading** exposes per-take assess + result dialog.

## BYOK provider (per-modality settings)

**Settings → AI providers** (`/settings/ai-providers`) configures Enjoy vs BYOK independently for LLM, ASR, TTS, and assessment. The screen renders a **stack of modality cards** — one per `ModalityKind` — so each surface reads as a cohesive settings page rather than four disjoint widgets.

| Modality | BYOK backends | Secret storage |
|----------|---------------|----------------|
| LLM | OpenAI-, Anthropic-, Google-compatible HTTP via `ai_sdk_dart` | `ModalityKind.llm` |
| ASR | OpenAI Whisper-compatible multipart **or** Azure Speech `transcribe` | `ModalityKind.asr` |
| TTS | OpenAI `/audio/speech` **or** Azure Speech `synthesize` | `ModalityKind.tts` |
| Assessment | Azure Speech pronunciation assessment (subscription key) | `ModalityKind.assessment` |

Translation, dictionary, and contextual translation follow the **LLM** provider when BYOK is selected (LLM-backed prompts, not Enjoy worker HTTP).

### Card layout (`ModalityProviderCard`)

Each modality is rendered through the shared [`ModalityProviderCard`](../../lib/features/ai/presentation/settings/widgets/modality_provider_card.dart) widget so the four surfaces stay visually consistent:

1. **Header** — modality icon (`auto_awesome_outlined`, `graphic_eq_rounded`, `record_voice_over_outlined`, `verified_outlined`) next to the title, subtitle, and a **provider pill** (`_ProviderPill`) that reflects the active provider (Enjoy / BYOK).
2. **Segmented provider control** — `EnjoySegmentedControl<AIProvider>` with `Enjoy AI` and `BYOK` segments. Disabled while a save is in flight.
3. **Inset BYOK panel** (`_ByokPanel`) — an `AnimatedSwitcher` reveals an inset surface when the provider switches to BYOK. Inside the panel:
   - LLM → `LlmByokForm` with a `SegmentedButton<LlmApiSpec>` for OpenAI / Anthropic / Google compatibility, plus a preset shortcut list and a "fetch models" affordance when the base URL is editable.
   - Speech (ASR / TTS) → `SpeechByokForm` with a `SegmentedButton<SpeechByokKind>` for OpenAI-compatible vs Azure Speech, switching between subscription-key fields and base-URL + model fields.
   - Assessment → `SpeechByokForm` (Azure-only, subscription key + region).

   The two pickers inside the BYOK panel are Material `SegmentedButton`s — the one place in the app where the Duet segmented control is not used, because their labels need two lines. See [app-ui.md § Shape, depth, interaction, motion](app-ui.md#shape-depth-interaction-motion).
4. **Footer** — a `Divider` separator, then a quiet row with a provider-status icon, the privacy/explainer text, an optional **Remove BYOK** button (only when BYOK is already saved), and a primary **Save** button with a loading spinner.

Keys are **masked** in storage and the field shows a saved-key preview chip (e.g. `sk-…1234`) so users can confirm the secret is persisted without revealing it.

### Persistence and security

- Non-secret config: Drift settings key `ai.modality_configs_v1` (`AiModalityConfigRepository`).
- Secrets: [`ByokSecretStore`](../../lib/data/api/byok_secret_store.dart) (secure storage per modality). It shares the app-wide [`secureStorageBackend`](../../lib/data/api/secure_storage_options.dart) with the auth token store, so a BYOK key is stored in the same keychain domain as the session tokens on every platform — on macOS that is the legacy keychain, which is the only one a Developer ID direct-download build can reach (see [ADR-0100](../decisions/0100-macos-direct-download-keychain.md)). A key saved by an older macOS build in the data-protection keychain has to be re-entered once. BYOK secrets are device-local, not account-scoped: signing out keeps them (unlike auth tokens), which the settings privacy notice states.
- Validation: [`ByokConfigValidator`](../../lib/features/ai/domain/byok_config_validator.dart) — HTTPS base URLs only, required fields per vendor. The URL guard ([`byok_url_guard.dart`](../../lib/core/validation/byok_url_guard.dart)) additionally rejects `localhost` / `127.0.0.1` and private IPv4 ranges (`10.*`, `172.16–31.*`, `192.168.*`) at validation time, so a provider base URL can never point back at the device or an internal network. Validation failures surface inline via `AppNotice.error` with localized keys from [`byok_validation_messages.dart`](../../lib/features/ai/presentation/settings/byok_validation_messages.dart).
- Missing secret at runtime: [`ByokNotConfiguredFailure`](../../lib/features/ai/domain/byok_not_configured_failure.dart) with localized message and link back to `/settings/ai-providers` (no silent Enjoy fallback).

### Capability routing

[`ai_capability_providers.dart`](../../lib/features/ai/application/ai_capability_providers.dart) resolves `Enjoy*Capability` vs `Byok*Capability` from `aiModalityConfigsProvider`. Feature code should use `*ServiceProvider`, not vendor HTTP in widgets.

### Error translation (`guardAiCall`)

Every `*Service` in [`ai_services.dart`](../../lib/features/ai/application/ai_services.dart) (`AsrService`, `ChatService`, `TranslationService`, `ContextualTranslationService`, `DictionaryService`, `TtsService`, `AssessmentService`) wraps its single Riverpod capability call in [`guardAiCall<T>()`](../../lib/features/ai/application/ai_api_failures.dart):

```dart
Future<AsrResult> transcribe(AsrRequest request) => guardAiCall(
      () => _ref.read(asrCapabilityProvider).transcribe(request),
    );
```

`guardAiCall` runs the body and translates any [`ApiException`](../../lib/data/api/api_exception.dart) thrown by the underlying REST client into the user-facing [`AppFailure`](../../lib/core/errors/app_failure.dart) hierarchy used by the AI presentation layer, via [`mapApiExceptionToAppFailure`](../../lib/features/ai/application/ai_api_failures.dart):

| `ApiException` | `AppFailure` |
|----------------|--------------|
| `statusCode == 401` (`isUnauthorized`) | `AuthFailure(code: AuthFailureCode.sessionRevoked)` |
| `statusCode == 402`, `byokProvider == false` | `CreditsFailure` — carries the worker 402 envelope (required / used / limit / resetAt) parsed best-effort from the response body |
| `statusCode == 402`, `byokProvider == true` | `ProviderBillingFailure` — the user's own provider rejected on billing; never shows the Enjoy subscription CTA |
| Any other | `NetworkFailure(statusCode: e.statusCode)` |

Centralising the catch means any future cross-cutting change (new `ApiException` subclasses, telemetry, context-specific failure codes) happens in one place for every AI capability instead of in N near-identical `try`/`catch` blocks. The `*ServiceProvider` access pattern at every call site is unchanged — only the service body shape differs.

#### Credits-exhausted presentation (spec 045)

Every Enjoy AI surface renders `CreditsFailure` through the shared seam in [`credits_failure_actions.dart`](../../lib/features/subscription/presentation/credits_failure_actions.dart): `creditsFailureMessage` (numbered "needs X credits, Y left today" + reset time when the envelope was parsed; generic copy otherwise), `creditsCtaLabel`, and `showCreditsFailureNotice`. Inline idioms (lookup rows, Craft cards, controller states) reuse the same builder and CTA, all pointing at `/subscription`. The AI playground is a documented exception — it keeps raw error output for diagnostics.

**Worker 402 envelope** (as seen by the client after `decodeJsonToCamel`; emitted by every worker 402 — AI routes, `POST /azure/tokens`, worker purchase routes):

```json
{
  "error": "credits_exhausted",
  "message": "<English server text — MUST NOT be rendered>",
  "required": 750,
  "limit": { "used": 800, "limit": 1000, "resetAt": "2026-08-31T00:00:00.000Z", "window": "daily", "label": "daily_credits", "scope": "user" }
}
```

Client rules:

- `required` / `limit.used` / `limit.limit` / `limit.resetAt` (ISO-8601, parsed as UTC, displayed localized) feed `CreditsFailure`; `window` / `label` / `scope` and the redundant `code` are unused today (single daily window).
- The server `message` is English-only copy and **must never be rendered** (locale mismatch).
- Parsing is best-effort and never throws: a missing key, non-map body, empty body, or JSON-decode fallback nulls every envelope field → generic fallback message. Classification is driven by the status code + non-BYOK origin, never by body sniffing.
- Keys arrive camelCased only. The Rails-side 402 body (subscription routes) is unverified and must not be assumed to carry this envelope.
- BYOK provider 402s never carry this envelope — they are identified by the `byokProvider` marker on `ApiException`.

Missing BYOK credentials are surfaced **before** the capability runs, by the `ByokNotConfigured*Capability` wrappers and [`ByokNotConfiguredFailure`](../../lib/features/ai/domain/byok_not_configured_failure.dart) — see [BYOK provider § Persistence and security](#persistence-and-security) above. The translation table above only applies to errors thrown by the resolved capability itself.

### Feature-side AI-call runner (`runAiCall`)

Where `guardAiCall` translates transport errors at the service layer, controllers and widgets that run one AI call and map its failure modes share [`runAiCall`](../../lib/features/ai/application/ai_call_runner.dart): it owns the try / credits / generic arms and the warning wording (`'$surface rejected: credits'` / `'$surface failed: $e'`), routing `CreditsFailure` to `onCredits` and every other error to `onGeneric`. Three features build on it: Craft's `runCraftAiCall` (busy-flag reset + `CraftFailure` mapping), the vocabulary review session's `_runAiFetch` (fetch → encode → persist chain, persist-null → `kVocabularyAiErrorPersistFailed`), and the shadow-reading recording-assessment flow (typed `RecordingAssessmentOutcome`). Two sites stay deliberately divergent: `auto_translate_controller` (auth arm + retry loop) and `pronounce_icon_button` (failures become `AppNotice` + subscription CTA at UI level); revisit if a third retry-loop or notice-mapping consumer appears.

### Debug UI

**Settings → Developer → AI playground** shows the active provider label per modality and exercises ASR, chat, translation, dictionary, and assessment.

The screen follows the Duet design language ([ADR-0093](../decisions/0093-duet-design-language.md)) on an `EnjoyPageKind.hub` page:

- **Active providers** — one grouped `EnjoyCard` with an `EnjoyIconTile` per modality (`robot` / `mic` / `speak` / `insights`, tinted by `enjoyTintForIcon`), hairline dividers, the provider label as the trailing value, and an `EnjoyPressable` row that pushes `/settings/ai-providers`.
- **Modality groups** — an `EnjoySectionHeader` per group (ASR, Chat, Translation, Dictionary, TTS / Assessment) with the resolved provider as the muted inline caption, above an `EnjoyCard` holding that group's fields and its run action.
- **Actions by hierarchy** — `EnjoyButton.primary` for the run action of each group, `EnjoyButton.secondary` for the supporting "pick audio file" input step, `EnjoyButton.ghost` for "clear output". No raw Material buttons or `Card`; no ink ripples.
- **Fields** — themed `TextField` / `InputDecoration`, matching the BYOK forms in `presentation/settings/`.
- **Output console** — a mono panel (`enjoyMonoStyle`) listing each response as its own entry, newest first, with error entries tinted from `colorScheme.error`. The panel is a fixed-height, internally scrollable `ListView.builder` that keeps only the most recent 200 entries (oldest evicted first), so a multi-hour session never grows the page layout or re-lays-out every past response. Empty until the first request, when it shows an `EnjoyIconOrb`. Raw error text is kept verbatim for diagnostics (the documented exception in the credits-failure seam above); a missing BYOK key additionally raises the usual `AppNotice` with a shortcut to the providers screen.
- **Loading** — the run action of the group in flight is disabled and swaps its label for a spinner, so a slow provider call has visible feedback.

## Not wired yet

- **`AIProvider.local`** (on-device models) remains a typed placeholder.

## Code layout

- Domain contracts and DTO-style models: `lib/features/ai/domain/`
- Enjoy implementations: `lib/features/ai/data/enjoy/`
- BYOK implementations: `lib/features/ai/data/byok/`
- Riverpod services and capability wiring: `lib/features/ai/application/` (incl. `ai_api_failures.dart` `guardAiCall` and `ai_call_runner.dart` `runAiCall`)
- Settings UI: `lib/features/ai/presentation/settings/`
  - Screen: `ai_providers_screen.dart` (privacy callout + stacked modality cards)
  - Shared modality card: `widgets/modality_provider_card.dart` (segmented provider, modality pill, inset BYOK panel, calmer footer)
  - Per-modality forms: `widgets/llm_byok_form.dart`, `widgets/speech_byok_form.dart`, `widgets/byok_api_key_field.dart`
- Playground UI: `ai_playground_screen.dart` (hub page, grouped provider card, mono output console), with the extracted siblings `ai_playground_sections.dart` (one form section per modality), `ai_playground_actions.dart` (the six modality runners, their busy guard, and the BYOK/Azure error mapping), `ai_playground_inputs.dart` (the text controllers and the picked audio file), `ai_playground_section.dart` (section card, `PlaygroundFormSection` wrapper, run-button label, picked-file chip), `ai_playground_provider_card.dart`, and `ai_playground_console_panel.dart`. The screen keeps the console truncation and the busy flag because those are what rebuild it; the runners keep the request formatting and the error mapping because those are what a modality call produces. Two console-related constants are deliberately in different files: `_maxConsoleEntries` (the 200-entry cap) stays in the screen state because that is what truncates, while `_consoleViewportHeight` lives in the panel because that is what renders. Do not "fix" the asymmetry by moving the cap into the panel — it would break the truncation.
- HTTP clients (Enjoy paths only): `lib/data/api/services/ai/`

## Consumers

Feature screens should depend on `*ServiceProvider` types in `application/`, not on `ApiClient` directly, so modality and provider selection stay in one place. Transcript dictionary lookup uses the same services — see [dictionary-lookup](dictionary-lookup.md).

## Verification

Automated: `flutter test test/features/ai/` and `packages/azure_speech/test/`. `test/features/ai/chat_service_test.dart` pins the `guardAiCall` translation by overriding `llmCapabilityProvider` with a stub that throws `ApiException 503` and asserting the future completes-with-error as an `AppFailure`. `test/features/ai/presentation/ai_playground_screen_test.dart` pins the playground's Aurora structure (hub page kind, `EnjoyCard` / `EnjoySectionHeader` / `EnjoyIconTile` / `EnjoyButton` counts, no Material `Card`), the console empty → filled → cleared flow, newest-first entry order, the 200-entry cap with lazy building, full-page reachability by scrolling at a phone-size surface, and the single-modality-at-a-time busy guard (one action in flight disables the other run buttons and spins only the running one). The full-structure censuses pump on a 1200×4000 test surface because the hub page's `ListView` builds only on-screen sections; the phone-size tests cover what real users experience.
