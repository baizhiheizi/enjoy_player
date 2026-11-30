/// Flashcard stage: centered card, action dispatch and the rating row.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/pronounce/application/pronounce_playback_controller.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_review_session.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_flashcard.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_flashcard_state.dart';
import 'package:enjoy_player/features/vocabulary/presentation/widgets/vocabulary_rating_bar.dart';

/// Watches the review session and renders the card plus, once flipped, the
/// rating row. Practice entry points stay owned by the screen.
class VocabularyReviewFlashcardStage extends ConsumerWidget {
  const VocabularyReviewFlashcardStage({
    super.key,
    required this.onPlayClip,
    required this.onOpenInPlayer,
    required this.onShadowReading,
  });

  final VoidCallback onPlayClip;
  final VoidCallback onOpenInPlayer;
  final VoidCallback onShadowReading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final session = ref.watch(vocabularyReviewSessionProvider);

    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: t.space16,
              vertical: t.space8,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: t.transcriptMaxListen),
                child: VocabularyFlashcard(
                  item: session.currentItem!,
                  primaryContext: session.currentPrimaryContext,
                  flipped: session.flipped,
                  fetchState: FlashcardFetchState(
                    dictionaryFetchInFlight: session.dictionaryFetchInFlight,
                    contextualFetchInFlight: session.contextualFetchInFlight,
                    clipPlayInFlight: session.clipPlayInFlight,
                    dictionaryError: session.dictionaryError,
                    contextualError: session.contextualError,
                    mediaError: session.mediaError,
                  ),
                  contextState: FlashcardContextState(
                    count: session.currentContextsCount,
                    index: session.currentActiveContextIndex,
                  ),
                  actions: FlashcardActions(
                    enabled: !session.practiceSheetOpen,
                    onPreviousContext: () => unawaited(
                      ref
                          .read(vocabularyReviewSessionProvider.notifier)
                          .selectPreviousContext(),
                    ),
                    onNextContext: () => unawaited(
                      ref
                          .read(vocabularyReviewSessionProvider.notifier)
                          .selectNextContext(),
                    ),
                    onFlip: () => ref
                        .read(vocabularyReviewSessionProvider.notifier)
                        .flip(),
                    onUnflip: () => ref
                        .read(vocabularyReviewSessionProvider.notifier)
                        .unflip(),
                    onFetchDictionary: () => unawaited(
                      ref
                          .read(vocabularyReviewSessionProvider.notifier)
                          .fetchDictionary(),
                    ),
                    onFetchContextual: () => unawaited(
                      ref
                          .read(vocabularyReviewSessionProvider.notifier)
                          .fetchContextualTranslation(),
                    ),
                    onPlayClip: onPlayClip,
                    onOpenInPlayer: onOpenInPlayer,
                    onShadowReading: onShadowReading,
                  ),
                ),
              ),
            ),
          ),
        ),
        if (session.flipped)
          Padding(
            padding: EdgeInsets.fromLTRB(
              t.space20,
              t.space8,
              t.space20,
              t.space16,
            ),
            child: VocabularyRatingBar(
              ratingInFlight:
                  session.ratingInFlight || session.practiceSheetOpen,
              onRate: (r) {
                unawaited(
                  ref.read(pronouncePlaybackControllerProvider.notifier).stop(),
                );
                unawaited(
                  ref.read(vocabularyReviewSessionProvider.notifier).rate(r),
                );
              },
            ),
          )
        else
          SizedBox(height: t.space8),
      ],
    );
  }
}
