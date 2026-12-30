/// Fullscreen vocabulary flashcard review session.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/routing/player_navigation.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/player/domain/player_launch_request.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_review_media.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_review_session.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_explanation_codec.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_review_practice.dart';
import 'package:enjoy_player/features/vocabulary/presentation/widgets/vocabulary_practice_sheet.dart';
import 'package:enjoy_player/features/vocabulary/presentation/widgets/vocabulary_review_flashcard_stage.dart';
import 'package:enjoy_player/features/vocabulary/presentation/widgets/vocabulary_review_session_complete_body.dart';
import 'package:enjoy_player/features/vocabulary/presentation/widgets/vocabulary_review_session_header.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class VocabularyReviewSessionScreen extends ConsumerStatefulWidget {
  const VocabularyReviewSessionScreen({super.key});

  @override
  ConsumerState<VocabularyReviewSessionScreen> createState() =>
      _VocabularyReviewSessionScreenState();
}

class _VocabularyReviewSessionScreenState
    extends ConsumerState<VocabularyReviewSessionScreen> {
  final _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final session = ref.read(vocabularyReviewSessionProvider);
      if (!session.hasActiveSession) {
        context.go(AppRoutes.vocabulary);
        return;
      }
      _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _exit() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.vocabulary);
    }
  }

  Future<void> _openPractice(ReviewPracticeMode mode) async {
    final notifier = ref.read(vocabularyReviewSessionProvider.notifier);
    if (mode == ReviewPracticeMode.clip) {
      notifier.preparePracticeClip();
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      await notifier.startPracticeClipPlayback();
    } else if (mode == ReviewPracticeMode.echo) {
      await notifier.openPracticeEcho();
    }
  }

  Future<void> _confirmOpenInPlayer() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showEnjoyConfirmDialog(
      context: context,
      title: l10n.vocabularyOpenInPlayer,
      message: l10n.vocabularyOpenInPlayerDescription,
      confirmLabel: l10n.vocabularyConfirmContinue,
      cancelLabel: l10n.vocabularyCancel,
    );
    if (confirmed != true || !mounted) return;

    final ctx = ref.read(vocabularyReviewSessionProvider).currentPrimaryContext;
    if (ctx == null || !vocabularyContextSupportsMediaActions(ctx)) {
      AppNotice.error(context, l10n.vocabularyMediaOpenFailed);
      return;
    }

    final window = mediaLocatorWindow(ctx.locator!);
    replacePlayerLaunch(
      context,
      PlayerLaunchRequest.vocabularyOpenSource(
        mediaId: ctx.sourceId,
        startSec: window.startSec,
        endSec: window.endSec,
      ),
    );
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final session = ref.read(vocabularyReviewSessionProvider);
    final notifier = ref.read(vocabularyReviewSessionProvider.notifier);
    if (!session.hasActiveSession) return KeyEventResult.ignored;

    if (session.practiceSheetOpen) {
      if (event.logicalKey == LogicalKeyboardKey.escape) {
        unawaited(notifier.clearPractice());
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    if (session.completed) {
      return KeyEventResult.ignored;
    }

    if (event.logicalKey == LogicalKeyboardKey.space) {
      notifier.toggleFlip();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
      notifier.skip();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      notifier.previous();
      return KeyEventResult.handled;
    }
    if (session.flipped && !session.ratingInFlight) {
      if (event.logicalKey == LogicalKeyboardKey.digit1 ||
          event.logicalKey == LogicalKeyboardKey.numpad1) {
        unawaited(notifier.rate(VocabularyRating.dontKnow));
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.digit2 ||
          event.logicalKey == LogicalKeyboardKey.numpad2) {
        unawaited(notifier.rate(VocabularyRating.know));
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.digit3 ||
          event.logicalKey == LogicalKeyboardKey.numpad3) {
        unawaited(notifier.rate(VocabularyRating.knowWell));
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  void _maybePrefetchContextual(ReviewSessionState session) {
    if (!session.flipped || session.contextualFetchInFlight) return;
    final ctx = session.currentPrimaryContext;
    if (ctx == null || ctx.text.trim().isEmpty) return;
    if (decodeContextualExplanation(ctx.explanation) != null) return;
    if (!ref.read(authIsSignedInProvider)) return;
    unawaited(
      ref
          .read(vocabularyReviewSessionProvider.notifier)
          .fetchContextualTranslation(),
    );
  }

  void _maybePrefetchDictionary(ReviewSessionState session) {
    if (!session.flipped || session.dictionaryFetchInFlight) return;
    final item = session.currentItem;
    if (item == null) return;
    if (decodeDictionaryExplanation(item.explanation) != null) return;
    if (!ref.read(authIsSignedInProvider)) return;
    unawaited(
      ref.read(vocabularyReviewSessionProvider.notifier).fetchDictionary(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final session = ref.watch(vocabularyReviewSessionProvider);

    ref.listen(vocabularyReviewSessionProvider, (prev, next) {
      if (next.flipped && prev?.flipped != true) {
        _maybePrefetchContextual(next);
        _maybePrefetchDictionary(next);
      }
    });

    if (!session.hasActiveSession) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.vocabularyTitle)),
        body: const SizedBox.shrink(),
      );
    }

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            SafeArea(
              child: session.completed
                  ? VocabularyReviewSessionCompleteBody(onDone: _exit)
                  : Column(
                      children: [
                        VocabularyReviewSessionHeader(
                          current: session.displayCurrent,
                          total: session.total,
                          canUndo: session.canUndo,
                          ratingInFlight: session.ratingInFlight,
                          onClose: _exit,
                          onUndo: () => unawaited(
                            ref
                                .read(vocabularyReviewSessionProvider.notifier)
                                .undo(),
                          ),
                          onSkip: () => ref
                              .read(vocabularyReviewSessionProvider.notifier)
                              .skip(),
                        ),
                        Expanded(
                          child: VocabularyReviewFlashcardStage(
                            onPlayClip: () => unawaited(
                              _openPractice(ReviewPracticeMode.clip),
                            ),
                            onOpenInPlayer: () =>
                                unawaited(_confirmOpenInPlayer()),
                            onShadowReading: () => unawaited(
                              _openPractice(ReviewPracticeMode.echo),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
            const VocabularyPracticeOverlay(),
          ],
        ),
      ),
    );
  }
}
