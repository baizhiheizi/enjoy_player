/// Fullscreen vocabulary flashcard review session.
library;

import 'dart:async';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/routing/player_navigation.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/domain/player_launch_request.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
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
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

final _log = logNamed('VocabularyReviewSessionScreen');

class VocabularyReviewSessionScreen extends ConsumerStatefulWidget {
  const VocabularyReviewSessionScreen({super.key});

  @override
  ConsumerState<VocabularyReviewSessionScreen> createState() =>
      _VocabularyReviewSessionScreenState();
}

class _VocabularyReviewSessionScreenState
    extends ConsumerState<VocabularyReviewSessionScreen> {
  final _focusNode = FocusNode();
  final List<(String, VocabularyRating)> _ratedHistory = [];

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

  void _recordAndRate(VocabularyRating rating) {
    final session = ref.read(vocabularyReviewSessionProvider);
    final itemId = session.currentItem?.id;
    if (itemId == null ||
        !session.flipped ||
        session.ratingInFlight ||
        session.completed ||
        session.practiceSheetOpen) {
      return;
    }
    _ratedHistory.add((itemId, rating));
    unawaited(_runRate(rating));
  }

  Future<void> _runRate(VocabularyRating rating) async {
    try {
      await ref.read(vocabularyReviewSessionProvider.notifier).rate(rating);
    } on Object catch (e, st) {
      _log.warning('rate failed: $e', e, st);
    }
  }

  void _undo() {
    final session = ref.read(vocabularyReviewSessionProvider);
    if (!session.canUndo || session.practiceSheetOpen) return;
    unawaited(_runUndo());
  }

  Future<void> _runUndo() async {
    try {
      await ref.read(vocabularyReviewSessionProvider.notifier).undo();
    } on Object catch (e, st) {
      _log.warning('undo failed: $e', e, st);
    }
  }

  int _tallyFor(VocabularyRating rating) {
    final latest = <String, VocabularyRating>{
      for (final (id, r) in _ratedHistory) id: r,
    };
    return latest.values.where((r) => r == rating).length;
  }

  bool _sameQueueIds(List<VocabularyItem> a, List<VocabularyItem> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id) return false;
    }
    return true;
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
      if (event.logicalKey == LogicalKeyboardKey.enter ||
          event.logicalKey == LogicalKeyboardKey.numpadEnter ||
          event.logicalKey == LogicalKeyboardKey.space ||
          event.logicalKey == LogicalKeyboardKey.escape) {
        _exit();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    if (event.logicalKey == LogicalKeyboardKey.escape) {
      _exit();
      return KeyEventResult.handled;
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
        _recordAndRate(VocabularyRating.dontKnow);
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.digit2 ||
          event.logicalKey == LogicalKeyboardKey.numpad2) {
        _recordAndRate(VocabularyRating.know);
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.digit3 ||
          event.logicalKey == LogicalKeyboardKey.numpad3) {
        _recordAndRate(VocabularyRating.knowWell);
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
      if (!next.hasActiveSession ||
          (prev != null && !_sameQueueIds(prev.queue, next.queue)) ||
          (next.ratedStack.isEmpty && !next.ratingInFlight)) {
        _ratedHistory.clear();
      } else if (!next.ratingInFlight &&
          _ratedHistory.length > next.ratedStack.length) {
        _ratedHistory.removeRange(next.ratedStack.length, _ratedHistory.length);
      }
      if (next.flipped && prev?.flipped != true) {
        _maybePrefetchContextual(next);
        _maybePrefetchDictionary(next);
      } else if (next.flipped &&
          prev?.currentPrimaryContext?.id != next.currentPrimaryContext?.id) {
        _maybePrefetchContextual(next);
      }
    });

    if (!session.hasActiveSession) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.vocabularyTitle)),
        body: const SizedBox.shrink(),
      );
    }

    return PopScope(
      canPop: !session.practiceSheetOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && session.practiceSheetOpen) {
          unawaited(
            ref.read(vocabularyReviewSessionProvider.notifier).clearPractice(),
          );
        }
      },
      child: Focus(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Scaffold(
          body: Stack(
            fit: StackFit.expand,
            children: [
              SafeArea(
                child: session.completed
                    ? VocabularyReviewSessionCompleteBody(
                        onDone: _exit,
                        knowWellCount: _tallyFor(VocabularyRating.knowWell),
                        knowCount: _tallyFor(VocabularyRating.know),
                        dontKnowCount: _tallyFor(VocabularyRating.dontKnow),
                      )
                    : Column(
                        children: [
                          VocabularyReviewSessionHeader(
                            current: session.displayCurrent,
                            total: session.total,
                            remaining: session.remaining,
                            canUndo: session.canUndo,
                            ratingInFlight: session.ratingInFlight,
                            onClose: _exit,
                            onUndo: _undo,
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
                              onRate: _recordAndRate,
                              onSkip: () => ref
                                  .read(
                                    vocabularyReviewSessionProvider.notifier,
                                  )
                                  .skip(),
                            ),
                          ),
                        ],
                      ),
              ),
              const VocabularyPracticeOverlay(),
            ],
          ),
        ),
      ),
    );
  }
}
