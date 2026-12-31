/// Application-layer facade for streaming and persisting highlight Craft remixes.
library;

import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/data/api/services/ai/craft_ai_api.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/domain/craft/craft_entry.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

export 'package:enjoy_player/data/api/services/ai/craft_ai_api.dart'
    show
        CraftAudioReadyEvent,
        CraftDoneEvent,
        CraftEntryCreatedEvent,
        CraftErrorEvent,
        CraftLongTextHandoffEvent,
        CraftRewriteDoneEvent,
        CraftSourceEvent,
        CraftStreamEvent;

final highlightCraftRemixServiceProvider = Provider<HighlightCraftRemixService>(
  HighlightCraftRemixService.new,
);

/// Bridges highlight remix UI with Craft streaming API and local persistence.
class HighlightCraftRemixService {
  const HighlightCraftRemixService(this._ref);

  final Ref _ref;

  Stream<CraftStreamEvent> streamCraftText({
    required String text,
    required String targetLanguage,
    String? nativeLanguage,
    String? contextChunk,
    Map<String, dynamic>? contextRef,
  }) => _ref
      .read(craftAiApiProvider)
      .streamCraftText(
        text: text,
        targetLanguage: targetLanguage,
        nativeLanguage: nativeLanguage,
        contextChunk: contextChunk,
        contextRef: contextRef,
      );

  Future<void> persistEntry(CraftEntryModel entry) => _ref
      .read(appDatabaseProvider)
      .craftEntryDao
      .insertRow(entry.toRow(serverUpdatedAt: entry.updatedAt));
}
