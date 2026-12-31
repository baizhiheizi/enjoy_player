/// Request payload for transcript dictionary / translation lookup sheet.
library;

import 'package:enjoy_player/features/vocabulary/domain/media_vocabulary_context.dart';

const Object _unset = Object();

final class LookupRequest {
  const LookupRequest({
    required this.selectedText,
    required this.sourceLanguage,
    required this.targetLanguage,
    this.contextualContext,
    this.mediaVocabularyContext,
    this.sourceContext,
  });

  final String selectedText;
  final String sourceLanguage;
  final String targetLanguage;

  /// Surrounding transcript text for contextual translation (LLM).
  final String? contextualContext;

  /// Persistable media context for add-to-vocabulary (null when unavailable).
  final MediaVocabularyContext? mediaVocabularyContext;

  /// The line the word came from, for the sheet's "In this audio" block
  /// (null for non-transcript callers).
  final LookupSourceContext? sourceContext;

  LookupRequest copyWith({
    String? selectedText,
    String? sourceLanguage,
    String? targetLanguage,
    Object? contextualContext = _unset,
    Object? mediaVocabularyContext = _unset,
    Object? sourceContext = _unset,
  }) {
    return LookupRequest(
      selectedText: selectedText ?? this.selectedText,
      sourceLanguage: sourceLanguage ?? this.sourceLanguage,
      targetLanguage: targetLanguage ?? this.targetLanguage,
      contextualContext: identical(contextualContext, _unset)
          ? this.contextualContext
          : contextualContext as String?,
      mediaVocabularyContext: identical(mediaVocabularyContext, _unset)
          ? this.mediaVocabularyContext
          : mediaVocabularyContext as MediaVocabularyContext?,
      sourceContext: identical(sourceContext, _unset)
          ? this.sourceContext
          : sourceContext as LookupSourceContext?,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LookupRequest &&
          selectedText == other.selectedText &&
          sourceLanguage == other.sourceLanguage &&
          targetLanguage == other.targetLanguage &&
          contextualContext == other.contextualContext &&
          mediaVocabularyContext == other.mediaVocabularyContext &&
          sourceContext == other.sourceContext;

  @override
  int get hashCode => Object.hash(
    selectedText,
    sourceLanguage,
    targetLanguage,
    contextualContext,
    mediaVocabularyContext,
    sourceContext,
  );
}

/// Display-only context for the lookup sheet's "In this audio" block.
final class LookupSourceContext {
  const LookupSourceContext({
    required this.isVideo,
    required this.startMs,
    required this.lineText,
  });

  final bool isVideo;
  final int startMs;
  final String lineText;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LookupSourceContext &&
          isVideo == other.isVideo &&
          startMs == other.startMs &&
          lineText == other.lineText;

  @override
  int get hashCode => Object.hash(isVideo, startMs, lineText);
}
