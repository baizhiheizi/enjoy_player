/// Flashcard front/back with Context / Dictionary segmented control.
library;

import 'dart:async';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/interaction/enjoy_tappable.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_avatar.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_segmented_control.dart';
import 'package:enjoy_player/core/utils/ipa_formatter.dart';
import 'package:enjoy_player/core/window/desktop_window.dart';
import 'package:enjoy_player/features/pronounce/application/pronounce_playback_controller.dart';
import 'package:enjoy_player/features/pronounce/domain/pronounce_target.dart';
import 'package:enjoy_player/features/pronounce/presentation/pronounce_icon_button.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_explanation_codec.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_flashcard_state.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_l10n.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_text_style.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_word_list.dart';
import 'package:enjoy_player/features/vocabulary/presentation/widgets/vocabulary_flashcard_context_tab.dart';
import 'package:enjoy_player/features/vocabulary/presentation/widgets/vocabulary_flashcard_dictionary_tab.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

part 'widgets/vocabulary_flashcard_back.dart';
part 'widgets/vocabulary_flashcard_front.dart';

class VocabularyFlashcard extends ConsumerWidget {
  const VocabularyFlashcard({
    super.key,
    required this.item,
    required this.primaryContext,
    required this.flipped,
    required this.actions,
    required this.fetchState,
    this.contextState = const FlashcardContextState(),
  });

  final VocabularyItem item;
  final VocabularyContext? primaryContext;
  final bool flipped;
  final FlashcardActions actions;
  final FlashcardFetchState fetchState;
  final FlashcardContextState contextState;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final localeTag = item.language;

    void stopPronounce() {
      unawaited(ref.read(pronouncePlaybackControllerProvider.notifier).stop());
    }

    return AnimatedSwitcher(
      duration: enjoyMotionDuration(context, t.motionStandard),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (currentChild, previousChildren) {
        return Stack(
          fit: StackFit.expand,
          alignment: Alignment.center,
          children: <Widget>[...previousChildren, ?currentChild],
        );
      },
      transitionBuilder: (child, animation) {
        return FadeTransition(opacity: animation, child: child);
      },
      child: flipped
          ? KeyedSubtree(
              key: const ValueKey('back'),
              child: _FlashcardBack(
                item: item,
                primaryContext: primaryContext,
                localeTag: localeTag,
                actions: actions,
                fetchState: fetchState,
                contextState: contextState,
                stopPronounce: stopPronounce,
              ),
            )
          : KeyedSubtree(
              key: const ValueKey('front'),
              child: _FlashcardFront(
                word: item.word,
                localeTag: localeTag,
                explanation: item.explanation,
                contextText: primaryContext?.text,
                onFlip: actions.enabled
                    ? () {
                        stopPronounce();
                        actions.onFlip();
                      }
                    : () {},
              ),
            ),
    );
  }
}
