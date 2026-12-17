# ADR-0118: Retire unmounted Craft 1.0 UI, controller, and `/craft/history` route

## Status

Accepted (supersedes [ADR-0060](0060-craft-voice-express-dual-mode.md) and [ADR-0061](0061-craft-first-class-history.md) §3–5; preserves ADR-0061 §1–2, [ADR-0062](0062-craft-history-remove-keeps-audio.md), and [ADR-0081](0081-crafted-audio-cloud-sync.md))

## Context

Craft 2.0 (`CraftScreen` + `CraftEntriesController`) replaced the Craft 1.0 Express/Advanced flow on `/craft`. A mount-site and dependency audit established that:

1. **Zero active mount sites remained for Craft 1.0:** `CraftHistoryScreen` on `/craft/history` had no UI links or navigation callers anywhere in `lib/`, and `CraftController` (Express/Advanced stages) was unmounted across the app.
2. **Dead wiring persisted across shared seams:** `ModalCloseHotkeyCommand` still checked `craftControllerProvider` (permanently `false`), `craft_service_providers.dart` still exposed `craftTranslatorProvider` and `craftTranscriberProvider`, `craft_failure_card.dart` still carried `CraftFailureCard`, `root_shell.dart` and `global_hotkey_commands.dart` still special-cased `/craft/*` sub-routes, and 71 unused `craft*` ARB keys remained in `lib/l10n/*.arb`.
3. **Shared infrastructure is still live:** Craft 2.0 long-text routing (`_routeLongTextToLibrary`), `provider = 'craft'` library items, cloud audio upload, and card playback still depend on `CraftLibraryRepository`, `CraftSynthesizer` / `CraftTtsServiceSynthesizer` / `craftSynthesizerProvider`, `CraftTimelineEnricher`, `WordBoundarySegmenter`, `CraftAudioCloudUploader`, `CraftAudioCache`, `CraftPreviewController`, `CraftPreferencesCtrl` / `CraftPreferences`, `CraftFailure`, `craft_request.dart`, and `CraftInlineFailure`.

## Decision

Retire the unmounted Craft 1.0 surface while keeping every shared Craft library, synthesis, sync, preferences, and inline-failure module intact:

1. **Delete Craft 1.0 modules and tests:** Remove the 43 unmounted Craft 1.0 files in `lib/features/craft/` (`CraftController` + stage mixins, `craftHistoryProvider`, `CraftAsrServiceTranscriber`, `CraftTranslationServiceTranslator`, `CraftStage` / `CraftJobState` / `CraftSaveResult` / `CraftTranscriber` / `CraftTranslator`, `ExpressFlow`, `AdvancedTools`, `CraftHistoryScreen`, and stage/tool widgets) and their 18 Craft 1.0 test files in `test/features/craft/`.
2. **Remove dead routes, hotkeys, and providers:**
   - Remove `/craft/history` and `CraftHistoryScreen` from `app_router.dart`, and simplify `/craft` checks in `root_shell.dart` and `global_hotkey_commands.dart`.
   - Remove the `craftControllerProvider` branches from `modal_close_hotkey_command.dart`.
   - Keep only `craftSynthesizerProvider` in `craft_service_providers.dart`, `CraftInlineFailure` in `craft_failure_card.dart`, and `CraftCardAudioEngine` methods in `craft_preview_controller.dart`.
   - Prune the 71 unused Craft 1.0 ARB keys across all `lib/l10n/*.arb` files and regenerate localizations.
3. **Preserve shared modules and live ADRs:**
   - **ADR-0061 §1–2:** Home `Craft` header action, Import chooser entry, and `global.craft` (`c`) hotkey continue routing to `/craft`.
   - **ADR-0062:** `CraftLibraryRepository.removeCraftHistoryRecord` (clearing `provider = 'craft'` → `'user'`) and `getCraftEditSource` / `updateCraftedFromText` remain intact in the data layer.
   - **ADR-0081:** `CraftAudioCloudUploader` continues uploading `provider = 'craft'` library items during sync.
   - **Craft 2.0 shared dependencies:** `CraftLibraryRepository` (`importCraftedFromText`, `findExistingCrafted`), `CraftSynthesizer`, `CraftTtsServiceSynthesizer`, `CraftTimelineEnricher`, `WordBoundarySegmenter`, `CraftAudioCache`, `CraftPreviewController`, `CraftPreferencesCtrl`, `CraftFailure`, `craft_request.dart`, and `CraftInlineFailure` remain unchanged in behavior.

## Consequences

- **Positive:** Eliminates 43 unmounted source files, 18 obsolete test files, a dead `/craft/history` route, dead Escape-key controller reads, and 71 unused localization keys per locale.
- **Neutral:** Existing `provider = 'craft'` items in local SQLite and cloud sync continue to play, sync, and display badges normally. Historical docs in `docs/decisions/0060-*` and `docs/decisions/0061-*` stay untouched with updated index notes in `docs/decisions/README.md`.
