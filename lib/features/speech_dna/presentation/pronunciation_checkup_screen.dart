/// Secondary Pronunciation Checkup screen (`/pronunciation`).
library;

import 'dart:async';

import 'package:enjoy_player/core/layout/enjoy_page_kind.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_page.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_refresh_indicator.dart';
import 'package:enjoy_player/core/theme/widgets/error_state.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/domain/craft_route.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/auth_required_callout.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/signed_in_gate.dart';
import 'package:enjoy_player/features/speech_dna/application/speech_dna_providers.dart';
import 'package:enjoy_player/features/speech_dna/presentation/widgets/speech_dna_focus_card.dart';
import 'package:enjoy_player/features/speech_dna/presentation/widgets/speech_dna_history_section.dart';
import 'package:enjoy_player/features/speech_dna/presentation/widgets/speech_dna_insufficient_view.dart';
import 'package:enjoy_player/features/speech_dna/presentation/widgets/speech_dna_round_card.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class PronunciationCheckupScreen extends ConsumerWidget {
  const PronunciationCheckupScreen({super.key});

  void _leave(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    router?.go('/');
  }

  Future<void> _saveToCraft(
    BuildContext context,
    WidgetRef ref,
    String sentence,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final ok = await ref
        .read(speechDnaControllerProvider.notifier)
        .saveToCraft(sentence);
    if (!context.mounted) return;
    if (ok) {
      final router = GoRouter.maybeOf(context);
      AppNotice.success(
        context,
        l10n.speechDnaSavedToCraft,
        action: router == null
            ? null
            : (
                label: l10n.speechDnaOpenCraftAction,
                onPressed: () =>
                    unawaited(router.push(kCraftBottomNavRoutePath)),
              ),
      );
    } else {
      AppNotice.error(context, l10n.speechDnaSaveToCraftFailed);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);

    ref.listen<Object?>(
      speechDnaControllerProvider.select((state) => state.lastError),
      (prev, next) {
        if (next == null || next == prev) return;
        AppNotice.error(context, l10n.speechDnaActionFailed);
        ref.read(speechDnaControllerProvider.notifier).clearError();
      },
    );

    return EnjoyPage(
      kind: EnjoyPageKind.hub,
      title: l10n.speechDnaTitle,
      showBack: true,
      body: (context, metrics) => SignedInGate(
        surface: AuthRequiredSurface.pronunciationCheckup,
        loading: _PronunciationCheckupSkeleton(metrics: metrics),
        builder: (context, _) {
          final overviewAsync = ref.watch(speechDnaOverviewProvider);
          final action = ref.watch(speechDnaControllerProvider);
          return EnjoyRefreshIndicator(
            onRefresh: () => ref
                .read(speechDnaControllerProvider.notifier)
                .refreshOverview(),
            child: overviewAsync.when(
              loading: () => _PronunciationCheckupSkeleton(metrics: metrics),
              error: (_, _) => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: metrics.padding(top: t.space32, bottom: t.space32),
                children: [
                  ErrorState(
                    message: l10n.speechDnaLoadFailed,
                    onRetry: () => ref.invalidate(speechDnaOverviewProvider),
                  ),
                ],
              ),
              data: (overview) {
                if (overview == null) {
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: metrics.padding(top: t.space32, bottom: t.space32),
                    children: [
                      SpeechDnaInsufficientView(
                        currentSamples: 0,
                        requiredSamples: 0,
                        onContinuePracticing: () => _leave(context),
                      ),
                    ],
                  );
                }

                final displayedRound =
                    action.roundOverride ?? overview.activeRound;
                final hasActiveRound =
                    displayedRound != null && !displayedRound.isCompleted;
                final showInsufficient =
                    !overview.isReady && displayedRound == null;

                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: metrics.padding(top: t.space16, bottom: 72),
                  children: [
                    if (showInsufficient)
                      SpeechDnaInsufficientView(
                        currentSamples: overview.currentSamples,
                        requiredSamples: overview.requiredSamples,
                        onContinuePracticing: () => _leave(context),
                      )
                    else ...[
                      if (overview.focus case final focus?) ...[
                        SpeechDnaFocusCard(
                          focus: focus,
                          canStartRound: !hasActiveRound,
                          startingRound: action.startingRound,
                          startLabel: displayedRound?.isCompleted == true
                              ? l10n.speechDnaNewRoundAction
                              : l10n.speechDnaStartRoundAction,
                          onStartRound: () => unawaited(
                            ref
                                .read(speechDnaControllerProvider.notifier)
                                .startRound(),
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],
                      if (displayedRound != null) ...[
                        SpeechDnaRoundCard(
                          round: displayedRound,
                          updatingDrillIndex: action.updatingDrillIndex,
                          submittingRetest: action.submittingRetest,
                          savingToCraftSentence: action.savingToCraftSentence,
                          savedCraftSentences: action.savedCraftSentences,
                          onToggleDrill: (drill) => unawaited(
                            ref
                                .read(speechDnaControllerProvider.notifier)
                                .toggleDrill(displayedRound, drill),
                          ),
                          onCompleteRetest: (score) => unawaited(
                            ref
                                .read(speechDnaControllerProvider.notifier)
                                .completeRetest(
                                  displayedRound,
                                  retestScore: score,
                                ),
                          ),
                          onSaveToCraft: (sentence) =>
                              unawaited(_saveToCraft(context, ref, sentence)),
                        ),
                        const SizedBox(height: 24),
                      ],
                    ],
                    if (overview.history.isNotEmpty || !showInsufficient)
                      SpeechDnaHistorySection(history: overview.history),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _PronunciationCheckupSkeleton extends StatelessWidget {
  const _PronunciationCheckupSkeleton({required this.metrics});

  final EnjoyPageMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return SkeletonTickerHost(
      child: ListView(
        key: const ValueKey<String>('speech-dna-loading-skeleton'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: metrics.padding(top: t.space16, bottom: t.space32),
        children: [
          EnjoyCard(
            padding: EdgeInsets.all(t.space20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Skeleton.line(width: 96, height: 11),
                SizedBox(height: t.space12),
                Skeleton.line(width: 72, height: 30),
                SizedBox(height: t.space12),
                Skeleton.line(width: double.infinity, height: 14),
                SizedBox(height: t.space20),
                Skeleton.line(width: double.infinity, height: 42),
                SizedBox(height: t.space12),
                Skeleton.line(width: double.infinity, height: 42),
              ],
            ),
          ),
          SizedBox(height: t.space20),
          EnjoyCard(
            padding: EdgeInsets.all(t.space20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Skeleton.line(width: 120, height: 12),
                SizedBox(height: t.space16),
                Skeleton.box(
                  width: double.infinity,
                  height: 76,
                  borderRadius: BorderRadius.circular(t.radiusMd),
                ),
                SizedBox(height: t.space12),
                Skeleton.box(
                  width: double.infinity,
                  height: 76,
                  borderRadius: BorderRadius.circular(t.radiusMd),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
