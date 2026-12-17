# Craft

AI-assisted shadow-reading workbench and long-text audio generation (`provider = 'craft'`).

See [docs/features/craft.md](../../docs/features/craft.md) for the full design.

## Key files

| Layer | File |
|-------|------|
| Domain | `domain/craft_entry.dart`, `domain/craft_failure.dart`, `domain/craft_preferences.dart`, `domain/craft_request.dart`, `domain/craft_synthesizer.dart`, `domain/word_boundary_segmenter.dart` |
| Application | `application/craft_entries_controller.dart`, `application/craft_audio_cache.dart`, `application/craft_audio_cloud_uploader.dart`, `application/craft_preferences_provider.dart`, `application/craft_preview_controller.dart`, `application/craft_service_providers.dart`, `application/craft_timeline_enricher.dart` |
| Data | `data/craft_library_repository.dart`, `data/craft_tts_service_synthesizer.dart` |
| Presentation | `presentation/craft_screen.dart`, `presentation/widgets/craft_entry_card.dart`, `presentation/widgets/craft_failure_card.dart` |
| AI wiring | `lib/features/ai/data/enjoy/enjoy_tts_capability.dart`, `lib/data/api/services/ai/craft_ai_api.dart`, `lib/data/api/services/craft_entries_api.dart` |

## ADRs

- [ADR-0043: Craft from Text Import](../../../docs/decisions/0043-craft-from-text-import.md)
- [ADR-0081: Crafted Audio Cloud Sync](../../../docs/decisions/0081-crafted-audio-cloud-sync.md)
- [ADR-0118: Retire Craft 1.0](../../../docs/decisions/0118-retire-craft-v1.md)
