/// Echo recorder body for the vocabulary practice sheet.
///
/// Recorder-only: no [PlayerController], WebView, or global echo activation.
/// Shows the context sentence above the shadow-reading controls so the learner
/// can read while recording.
library;

import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/echo/echo_region_key.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/shadow_reading_panel.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_text_style.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

@visibleForTesting
ShadowReadingPanel buildVocabularyEchoRecorder({
  required VocabularyContext contextItem,
  required String language,
}) {
  final locator = contextItem.locator!;
  final targetType = switch (contextItem.sourceType) {
    VocabularySourceType.audio => 'Audio',
    VocabularySourceType.video => 'Video',
    VocabularySourceType.ebook => 'Video',
  };
  return ShadowReadingPanel(
    region: EchoRegionKey(
      targetId: contextItem.sourceId,
      targetType: targetType,
      language: language,
      startMs: locator.start,
      durationMs: locator.duration,
      referenceText: contextItem.text,
    ),
    echoActive: true,
    analyticsSurface: AnalyticsEvents.surfaceFlashcard,
  );
}

class VocabularyPracticeEchoBody extends ConsumerWidget {
  const VocabularyPracticeEchoBody({
    super.key,
    required this.contextItem,
    required this.language,
    required this.word,
  });

  final VocabularyContext contextItem;
  final String language;

  /// Vocabulary item word — highlighted inside the context sentence.
  final String word;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final locator = contextItem.locator;
    if (locator == null) return const SizedBox.shrink();

    final fallbackBase = tt.bodyLarge ?? DefaultTextStyle.of(context).style;
    final resolvedReadingBase =
        tt.bodyLarge?.copyWith(height: 1.55, color: t.ink) ?? fallbackBase;
    final resolvedReadingHighlight = resolvedReadingBase.copyWith(
      fontWeight: FontWeight.w600,
      color: t.ink,
      backgroundColor: t.originalSoft,
    );

    return Padding(
      padding: EdgeInsets.only(bottom: t.space8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          VocabularyEchoReadingText(
            text: contextItem.text,
            word: word,
            baseStyle: resolvedReadingBase,
            highlightStyle: resolvedReadingHighlight,
          ),
          SizedBox(height: t.space16),
          buildVocabularyEchoRecorder(
            contextItem: contextItem,
            language: language,
          ),
        ],
      ),
    );
  }
}

/// Context sentence shown above the recorder for reading practice.
@visibleForTesting
class VocabularyEchoReadingText extends StatelessWidget {
  const VocabularyEchoReadingText({
    super.key,
    required this.text,
    required this.word,
    required this.baseStyle,
    required this.highlightStyle,
  });

  final String text;
  final String word;
  final TextStyle baseStyle;
  final TextStyle highlightStyle;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: BorderDirectional(
          start: BorderSide(width: 3, color: t.original.withValues(alpha: 0.5)),
        ),
      ),
      child: Padding(
        padding: EdgeInsetsDirectional.only(start: t.space12 + 2),
        child: Text.rich(
          TextSpan(
            children: highlightVocabularyWord(
              text: text,
              word: word,
              base: baseStyle,
              highlight: highlightStyle,
            ),
          ),
        ),
      ),
    );
  }
}
