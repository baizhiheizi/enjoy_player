/// Single-flight onboarding tip start / complete / dismiss orchestration.
library;

import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/features/onboarding/application/onboarding_progress_provider.dart';
import 'package:enjoy_player/features/onboarding/domain/onboarding_tip_id.dart';
import 'package:enjoy_player/features/onboarding/domain/tip_eligibility.dart';
import 'package:enjoy_player/features/onboarding/domain/tip_progress.dart';

part 'onboarding_controller.g.dart';

final _log = logNamed('OnboardingController');

/// Presentation bridge used by [OnboardingController] to query and drive the
/// active showcase overlay without importing UI packages.
abstract interface class OnboardingShowcaseDriver {
  bool isTargetRendered(OnboardingTipId tip);

  void startShowCase(OnboardingTipId tip);

  void dismiss();

  Future<void> waitForNextFrame();
}

@Riverpod(keepAlive: true)
class OnboardingController extends _$OnboardingController {
  bool _active = false;
  bool _completedByTarget = false;
  bool _presented = false;
  OnboardingTipId? _activeTip;
  String? _activeMediaId;
  TriggerContext? _lastPracticeCtx;
  TriggerContext? _lastHomeCtx;
  OnboardingShowcaseDriver? _driver;

  @override
  int build() => 0;

  bool get isActive => _active;

  void attachDriver(OnboardingShowcaseDriver driver) {
    _driver = driver;
  }

  void detachDriver(OnboardingShowcaseDriver driver) {
    if (identical(_driver, driver)) {
      _driver = null;
    }
  }

  Future<void> tryStartHomeEntries(TriggerContext ctx) async {
    _lastHomeCtx = ctx;
    if (_active) return;
    final progress = await ref.read(onboardingProgressProvider.future);
    if (!ref.mounted) return;
    if (!TipEligibility.homeEntriesEligible(ctx, progress)) return;
    final tips = TipEligibility.pendingHomeTips(progress);
    if (tips.isEmpty) return;
    await _startTip(tips.first, mediaId: null);
  }

  Future<void> tryStartEmptyTranscript(TriggerContext ctx) async {
    if (_active) return;
    if (ctx.hasTranscript) return;
    final progress = await ref.read(onboardingProgressProvider.future);
    if (!ref.mounted) return;
    if (!TipEligibility.emptyTranscriptEligible(ctx, progress)) return;
    final tip = TipEligibility.emptyTranscriptTip(isYoutube: ctx.isYoutube);
    _activeMediaId = ctx.mediaId;
    await _startTip(tip, mediaId: ctx.mediaId);
  }

  Future<void> tryStartPracticeChain(TriggerContext ctx) async {
    _lastPracticeCtx = ctx;
    if (_active) return;
    var progress = await ref.read(onboardingProgressProvider.future);
    if (!ref.mounted) return;

    if (TipEligibility.shouldSoftCompleteEcho(ctx, progress)) {
      await ref
          .read(onboardingProgressProvider.notifier)
          .markGlobal(OnboardingTipId.playerEcho, TipStatus.completed);
      if (!ref.mounted) return;
      progress = await ref.read(onboardingProgressProvider.future);
      if (!ref.mounted) return;
    }

    var tip = TipEligibility.nextPracticeTipToShow(ctx, progress);
    if (tip == null) return;
    if (tip == OnboardingTipId.playerEcho && ctx.echoActive) {
      await ref
          .read(onboardingProgressProvider.notifier)
          .markGlobal(OnboardingTipId.playerEcho, TipStatus.completed);
      if (!ref.mounted) return;
      progress = await ref.read(onboardingProgressProvider.future);
      if (!ref.mounted) return;
      tip = TipEligibility.nextPracticeTipToShow(ctx, progress);
      if (tip == null) return;
    }
    await _startTip(tip, mediaId: ctx.mediaId);
  }

  Future<void> onTranscriptAvailable(String mediaId) async {
    if (mediaId.isEmpty) return;
    await ref
        .read(onboardingProgressProvider.notifier)
        .markEmptyTranscript(mediaId, TipStatus.completed);
    if (!ref.mounted) return;
    if (_active &&
        _activeTip?.isPerMedia == true &&
        _activeMediaId == mediaId) {
      dismissActive();
    }
  }

  /// Called from ShowcaseView.onStart once a tip overlay is actually shown.
  void onShowcaseStarted() {
    _presented = true;
  }

  Future<void> _startTip(
    OnboardingTipId tip, {
    required String? mediaId,
  }) async {
    if (_active) return;

    final mounted = await _waitForTarget(tip);
    if (!ref.mounted) return;
    if (!mounted) {
      _log.fine('defer startShowCase ${tip.id}: target not mounted');
      return;
    }
    if (_active) return;

    await _scheduleStartShowCase(tip, mediaId: mediaId);
  }

  Future<bool> _waitForTarget(OnboardingTipId tip, {int maxFrames = 48}) async {
    final driver = _driver;
    if (driver == null) return false;
    for (var i = 0; i < maxFrames; i++) {
      if (driver.isTargetRendered(tip)) return true;
      await driver.waitForNextFrame();
      if (!ref.mounted) return false;
    }
    return driver.isTargetRendered(tip);
  }

  Future<void> _scheduleStartShowCase(
    OnboardingTipId tip, {
    required String? mediaId,
  }) async {
    final driver = _driver;
    if (driver == null) return;
    await driver.waitForNextFrame();
    if (_active || !ref.mounted) return;
    if (!driver.isTargetRendered(tip)) {
      _log.fine('abort startShowCase ${tip.id}: target lost');
      return;
    }
    try {
      _active = true;
      _presented = false;
      _completedByTarget = false;
      _activeTip = tip;
      _activeMediaId = mediaId;
      state++;
      driver.startShowCase(tip);
      _log.fine('startShowCase ${tip.id}');
    } on Object catch (e, st) {
      _active = false;
      _presented = false;
      _activeTip = null;
      _activeMediaId = null;
      _log.warning('startShowCase failed: $e', e, st);
    }
  }

  void onShowcaseFinished() {
    unawaited(_finalizeActive(completed: true, chainNext: true));
  }

  void onShowcaseDismissed(Object? key) {
    scheduleMicrotask(() {
      unawaited(
        _finalizeActive(
          completed: _completedByTarget,
          chainNext: _completedByTarget,
        ),
      );
    });
  }

  /// Marks [tip] completed (learn-by-doing). Safe to call from the real control
  /// even when the showcase overlay did not receive the tap.
  Future<void> onTargetActed(OnboardingTipId tip) async {
    _completedByTarget = true;
    _presented = true;
    await _persistCompleted(tip);
  }

  Future<void> _persistCompleted(OnboardingTipId tip) async {
    final progress = ref.read(onboardingProgressProvider.notifier);
    if (tip.isPerMedia) {
      final mediaId = _activeMediaId;
      if (mediaId != null) {
        await progress.markEmptyTranscript(mediaId, TipStatus.completed);
      }
      return;
    }
    await progress.markGlobal(tip, TipStatus.completed);
  }

  Future<void> _finalizeActive({
    required bool completed,
    required bool chainNext,
  }) async {
    if (!_active && _activeTip == null) return;
    final tip = _activeTip;
    final mediaId = _activeMediaId;
    final treatedComplete = completed || _completedByTarget;
    final wasPresented = _presented || _completedByTarget;
    _active = false;
    _completedByTarget = false;
    _presented = false;
    _activeTip = null;
    _activeMediaId = null;
    state++;
    if (tip == null) return;

    if (!wasPresented) {
      _log.fine('ignore unpresented finish for ${tip.id}');
      return;
    }

    final progress = ref.read(onboardingProgressProvider.notifier);
    final already = tip.isPerMedia
        ? (mediaId == null
              ? TipStatus.pending
              : await progress.statusOfEmptyTranscript(mediaId))
        : progress.statusOfGlobal(tip);
    if (!ref.mounted) return;

    if (!already.isResolved) {
      final status = treatedComplete ? TipStatus.completed : TipStatus.skipped;
      if (tip.isPerMedia) {
        if (mediaId != null) {
          await progress.markEmptyTranscript(mediaId, status);
          if (!ref.mounted) return;
        }
      } else {
        await progress.markGlobal(tip, status);
        if (!ref.mounted) return;
      }
    }

    if (!treatedComplete &&
        tip.sequenceId == OnboardingSequenceId.homeEntries) {
      for (final homeTip in kHomeEntriesOrder) {
        if (!progress.statusOfGlobal(homeTip).isResolved) {
          await progress.markGlobal(homeTip, TipStatus.skipped);
          if (!ref.mounted) return;
        }
      }
      return;
    }

    if (!chainNext || !treatedComplete) return;

    final homeCtx = _lastHomeCtx;
    if (homeCtx != null && tip.sequenceId == OnboardingSequenceId.homeEntries) {
      await tryStartHomeEntries(homeCtx);
      return;
    }
    final practiceCtx = _lastPracticeCtx;
    if (practiceCtx != null &&
        tip.sequenceId == OnboardingSequenceId.playerPractice) {
      await tryStartPracticeChain(practiceCtx);
    }
  }

  void dismissActive() {
    if (!_active) return;
    final driver = _driver;
    if (driver == null) {
      unawaited(_finalizeActive(completed: false, chainNext: false));
      return;
    }
    try {
      driver.dismiss();
    } on Object catch (e, st) {
      _log.fine('dismissActive: $e', e, st);
      unawaited(_finalizeActive(completed: false, chainNext: false));
    }
  }

  void onRouteOrMediaChanged() {
    dismissActive();
  }
}
