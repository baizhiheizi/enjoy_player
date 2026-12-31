/// Rebuild-isolated Riverpod slot widgets for the Craft screen.
library;

import 'dart:async';

import 'package:enjoy_player/core/layout/enjoy_page_kind.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_arbiter.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_controller.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_daily_echo_banner.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_day_grouped_feed.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_empty_feed.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_failure_banner.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_input_dock.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_status_banners.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_top_controls.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class CraftTopBarSlot extends ConsumerWidget {
  const CraftTopBarSlot({
    required this.isWide,
    required this.showBackButton,
    required this.horizontalInset,
    required this.resolveTodayCount,
    required this.onBack,
    required this.onPickLanguageVoice,
    super.key,
  });

  final bool isWide;
  final bool showBackButton;
  final double horizontalInset;
  final int Function(List<CraftEntryModel>) resolveTodayCount;
  final VoidCallback onBack;
  final VoidCallback onPickLanguageVoice;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final top = ref.watch(
      craftEntriesControllerProvider.select(
        (s) => (
          targetLanguage: s.targetLanguage,
          activeVoice: s.activeVoice,
          showIpa: s.showIpa,
          isDailyEchoActive: s.isDailyEchoActive,
        ),
      ),
    );
    final persisted =
        ref.watch(craftEntriesStreamProvider).value ??
        const <CraftEntryModel>[];
    final todayCount = resolveTodayCount(persisted);
    final ctrl = ref.read(craftEntriesControllerProvider.notifier);

    return CraftTopBar(
      isWide: isWide,
      showBackButton: showBackButton,
      horizontalInset: horizontalInset,
      targetLanguage: top.targetLanguage,
      activeVoice: top.activeVoice,
      showIpa: top.showIpa,
      todayCount: todayCount,
      isDailyEchoActive: top.isDailyEchoActive,
      onBack: onBack,
      onToggleIpa: () => unawaited(ctrl.toggleShowIpa()),
      onPickLanguageVoice: onPickLanguageVoice,
      onEchoToday: todayCount > 0
          ? () => unawaited(ctrl.startDailyEcho())
          : null,
    );
  }
}

class CraftBannersSlot extends ConsumerWidget {
  const CraftBannersSlot({
    required this.metrics,
    required this.l10n,
    required this.resolveFeed,
    super.key,
  });

  final EnjoyPageMetrics metrics;
  final AppLocalizations l10n;
  final List<CraftEntryModel> Function(List<CraftEntryModel>, CraftEntryModel?)
  resolveFeed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final b = ref.watch(
      craftEntriesControllerProvider.select(
        (s) => (
          isDailyEchoActive: s.isDailyEchoActive,
          dailyEchoIndex: s.dailyEchoIndex,
          dailyEchoTotal: s.dailyEchoIds.length,
          longAudioPhase: s.longAudioPhase,
          isPreparingDraft: s.isPreparingDraft,
          longTextPhase: s.longTextPhase,
          failure: s.failure,
          hasDraftReview: s.draftReview != null,
          hasPendingLongAudio: s.hasPendingLongAudio,
        ),
      ),
    );
    final ctrl = ref.read(craftEntriesControllerProvider.notifier);
    final showStatus =
        b.longAudioPhase != null ||
        b.isPreparingDraft ||
        b.longTextPhase != null;
    final showFailure = b.failure != null && !b.hasDraftReview;

    if (!b.isDailyEchoActive && !showStatus && !showFailure) {
      return const SizedBox.shrink();
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (b.isDailyEchoActive)
          Padding(
            padding: metrics.padding(top: t.space12, bottom: 0),
            child: CraftDailyEchoBanner(
              current: b.dailyEchoIndex + 1,
              total: b.dailyEchoTotal,
              onNext: () {
                final persisted =
                    ref.read(craftEntriesStreamProvider).value ??
                    const <CraftEntryModel>[];
                final streaming = ref
                    .read(craftEntriesControllerProvider)
                    .streamingEntry;
                unawaited(
                  ctrl.nextDailyEcho(resolveFeed(persisted, streaming)),
                );
              },
              onStop: ctrl.stopDailyEcho,
            ),
          ),
        if (showStatus)
          Padding(
            padding: metrics.padding(top: t.space12, bottom: 0),
            child: CraftStatusBanners(
              longAudioPhase: b.longAudioPhase,
              isPreparingDraft: b.isPreparingDraft,
              longTextPhase: b.longTextPhase,
            ),
          ),
        if (showFailure)
          Padding(
            padding: metrics.padding(top: t.space12, bottom: 0),
            child: CraftFailureBanner(
              failure: b.failure!,
              l10n: l10n,
              onRetryLongAudio:
                  b.hasPendingLongAudio &&
                      b.longAudioPhase == null &&
                      !b.isPreparingDraft
                  ? () => unawaited(ctrl.retryPendingLongAudio())
                  : null,
              onDiscardLongAudio: b.hasPendingLongAudio
                  ? () => unawaited(ctrl.discardPendingLongAudio())
                  : null,
              onDismiss: ctrl.clearFailure,
            ),
          ),
      ],
    );
  }
}

class CraftFeedSlot extends ConsumerWidget {
  const CraftFeedSlot({
    required this.metrics,
    required this.isWide,
    required this.prompts,
    required this.allowOpenPlayer,
    required this.resolveTodayCount,
    required this.resolveFeed,
    required this.onSubmitPrompt,
    super.key,
  });

  final EnjoyPageMetrics metrics;
  final bool isWide;
  final List<String> prompts;
  final bool allowOpenPlayer;
  final int Function(List<CraftEntryModel>) resolveTodayCount;
  final List<CraftEntryModel> Function(List<CraftEntryModel>, CraftEntryModel?)
  resolveFeed;
  final ValueChanged<String> onSubmitPrompt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final state = ref.watch(craftEntriesControllerProvider);
    final entriesAsync = ref.watch(craftEntriesStreamProvider);
    if (entriesAsync.isLoading &&
        !entriesAsync.hasValue &&
        state.streamingEntry == null) {
      return const SizedBox.shrink(key: ValueKey('craft-feed-loading'));
    }
    final persisted = entriesAsync.value ?? const <CraftEntryModel>[];
    final todayCount = resolveTodayCount(persisted);
    final feed = resolveFeed(persisted, state.streamingEntry);
    final onEchoToday = todayCount > 0
        ? () => unawaited(
            ref.read(craftEntriesControllerProvider.notifier).startDailyEcho(),
          )
        : null;

    if (feed.isEmpty) {
      return CraftEmptyFeed(
        prompts: prompts,
        onSubmitPrompt: onSubmitPrompt,
        padding: metrics.padding(top: t.space12, bottom: t.space12),
      );
    }

    return Stack(
      children: [
        CustomScrollView(
          slivers: [
            SliverPadding(
              padding: metrics.padding(top: t.space12, bottom: t.space24),
              sliver: CraftDayGroupedFeed(
                feed: feed,
                state: state,
                isWide: isWide,
                todayCount: todayCount,
                allowOpenPlayer: allowOpenPlayer,
                onEchoToday: onEchoToday,
              ),
            ),
          ],
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 12,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [t.ground.withValues(alpha: 0), t.ground],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class CraftInputDockSlot extends ConsumerWidget {
  const CraftInputDockSlot({
    required this.controller,
    required this.isWide,
    required this.prompts,
    required this.onSubmittedText,
    required this.onSubmittedPromptText,
    required this.onUpgradeVoiceLimit,
    super.key,
  });

  final TextEditingController controller;
  final bool isWide;
  final List<String> prompts;
  final VoidCallback onSubmittedText;
  final ValueChanged<String> onSubmittedPromptText;
  final VoidCallback? onUpgradeVoiceLimit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dock = ref.watch(
      craftEntriesControllerProvider.select(
        (s) => (
          isCapturing: s.isCapturing,
          isStartingCapture: s.isStartingCapture,
          isVoicePaused: s.isVoicePaused,
          isVoiceLimitReached: s.isVoiceLimitReached,
          maxVoiceDurationSeconds: s.capabilities.maxVoiceDurationSeconds,
          asrCreditsPerMinute: s.capabilities.asrCreditsPerMinute,
          reviewBeforeCraft: s.reviewBeforeCraft,
          textBlocked: s.textBlocked,
          voiceBlocked: s.voiceBlocked,
        ),
      ),
    );
    final ctrl = ref.read(craftEntriesControllerProvider.notifier);

    return CraftInputDock(
      controller: controller,
      isCapturing: dock.isCapturing,
      isStartingCapture: dock.isStartingCapture,
      isPaused: dock.isVoicePaused,
      isVoiceLimitReached: dock.isVoiceLimitReached,
      maxDurationSeconds: dock.maxVoiceDurationSeconds,
      asrCreditsPerMinute: dock.asrCreditsPerMinute,
      hasExtendedVoiceLimit: dock.maxVoiceDurationSeconds >= 600,
      reviewBeforeCraft: dock.reviewBeforeCraft,
      getElapsedMs: ctrl.getVoiceCaptureElapsedMs,
      onToggleReviewBeforeCraft: () =>
          unawaited(ctrl.toggleReviewBeforeCraft()),
      onPauseCapture: () => unawaited(ctrl.pauseVoiceCapture()),
      onResumeCapture: () => unawaited(ctrl.resumeVoiceCapture()),
      onUpgradeVoiceLimit: onUpgradeVoiceLimit,
      isBusy: dock.textBlocked,
      voiceBlocked: dock.voiceBlocked,
      amplitude: craftCaptureAmplitudeDb,
      isWide: isWide,
      inspirationPrompts: prompts,
      onSubmittedText: onSubmittedText,
      onSubmittedPromptText: onSubmittedPromptText,
      onStartCapture: () => unawaited(ctrl.startVoiceCapture()),
      onStopCapture: () => unawaited(ctrl.stopAndSubmitVoice()),
      onCancelCapture: () => unawaited(ctrl.cancelCapture()),
    );
  }
}
