/// Flashcard stage: centered card with card-keyed switcher and constant-height
/// footer slot (Show answer on front, rating bar on back) to prevent layout jump.
library;

import 'dart:async';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/features/pronounce/application/pronounce_playback_controller.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_review_session.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_flashcard.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_flashcard_state.dart';
import 'package:enjoy_player/features/vocabulary/presentation/widgets/vocabulary_rating_bar.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const double _kDesktopCardMaxHeight = 560;
const double _kFooterMinHeight = 76;

/// Watches the review session and renders the card plus a constant-height
/// footer slot. Practice entry points and rating tallying stay owned by the screen.
class VocabularyReviewFlashcardStage extends ConsumerWidget {
  const VocabularyReviewFlashcardStage({
    super.key,
    required this.onPlayClip,
    required this.onOpenInPlayer,
    required this.onShadowReading,
    required this.onRate,
    required this.onSkip,
  });

  final VoidCallback onPlayClip;
  final VoidCallback onOpenInPlayer;
  final VoidCallback onShadowReading;
  final ValueChanged<VocabularyRating> onRate;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final session = ref.watch(vocabularyReviewSessionProvider);
    final item = session.currentItem!;
    final wide = MediaQuery.sizeOf(context).width >= t.breakpointCompact;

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
                constraints: BoxConstraints(
                  maxWidth: t.transcriptMaxListen,
                  maxHeight: wide ? _kDesktopCardMaxHeight : double.infinity,
                ),
                child: AnimatedSwitcher(
                  duration: enjoyMotionDuration(context, t.motionFast),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  layoutBuilder: (currentChild, previousChildren) => Stack(
                    fit: StackFit.expand,
                    alignment: Alignment.center,
                    children: [...previousChildren, ?currentChild],
                  ),
                  child: VocabularyFlashcard(
                    key: ValueKey('card-${item.id}'),
                    item: item,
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
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            t.space16,
            t.space8,
            t.space16,
            t.space16,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: _kFooterMinHeight),
            child: AnimatedSwitcher(
              duration: enjoyMotionDuration(context, t.motionFast),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: session.flipped
                  ? KeyedSubtree(
                      key: const ValueKey('footer-rating'),
                      child: VocabularyRatingBar(
                        item: item,
                        ratingInFlight:
                            session.ratingInFlight || session.practiceSheetOpen,
                        onRate: (r) {
                          unawaited(
                            ref
                                .read(
                                  pronouncePlaybackControllerProvider.notifier,
                                )
                                .stop(),
                          );
                          onRate(r);
                        },
                        onSkip: onSkip,
                      ),
                    )
                  : KeyedSubtree(
                      key: const ValueKey('footer-show-answer'),
                      child: Center(
                        child: Wrap(
                          spacing: t.space12,
                          runSpacing: t.space8,
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            EnjoyButton.brand(
                              onPressed: session.practiceSheetOpen
                                  ? null
                                  : () {
                                      unawaited(
                                        ref
                                            .read(
                                              pronouncePlaybackControllerProvider
                                                  .notifier,
                                            )
                                            .stop(),
                                      );
                                      ref
                                          .read(
                                            vocabularyReviewSessionProvider
                                                .notifier,
                                          )
                                          .flip();
                                    },
                              child: Text(l10n.vocabularyShowAnswer),
                            ),
                            EnjoyButton.ghost(
                              size: EnjoyButtonSize.small,
                              onPressed:
                                  session.ratingInFlight ||
                                      session.practiceSheetOpen
                                  ? null
                                  : onSkip,
                              child: Text(l10n.vocabularySkip),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}
