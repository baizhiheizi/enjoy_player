/// Stepped modal sheet for Home "Today's 5 minutes" practice sessions.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/audio/mic_capture_session.dart';
import 'package:enjoy_player/core/audio/recording_preview_player_provider.dart';
import 'package:enjoy_player/core/routing/player_navigation.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_drag_handle.dart';
import 'package:enjoy_player/features/player/domain/player_launch_request.dart';
import 'package:enjoy_player/features/sample/presentation/starter_sample_actions.dart';
import 'package:enjoy_player/features/today_five/application/today_five_blind_recall_recorder.dart';
import 'package:enjoy_player/features/today_five/application/today_five_provider.dart';
import 'package:enjoy_player/features/today_five/domain/today_five_plan.dart';
import 'package:enjoy_player/features/today_five/presentation/today_five_session_views.dart';

Future<void> showTodayFiveSession(
  BuildContext context,
  WidgetRef ref,
  TodayFivePlan plan,
) async {
  final selected = await showEnjoySheet<TodayFiveItem?>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => TodayFiveSessionSheet(plan: plan),
  );
  if (selected == null || !context.mounted) return;
  await _openTodayFiveSource(context, ref, selected);
}

Future<void> _openTodayFiveSource(
  BuildContext context,
  WidgetRef ref,
  TodayFiveItem item,
) async {
  if (item.isSample) {
    await launchStarterSample(context, ref);
    return;
  }
  if (item.mediaId case final mediaId?) {
    openPlayerLaunch(
      context,
      PlayerLaunchRequest(
        mediaId: mediaId,
        startSec: item.startSec,
        endSec: item.endSec,
        autoplay: true,
        activateClipWindow: item.startSec != null && item.endSec != null,
        restoreSession: false,
      ),
    );
    return;
  }
  if (item.craftEntryId != null) {
    await context.push('/craft');
  }
}

class TodayFiveSessionSheet extends ConsumerStatefulWidget {
  const TodayFiveSessionSheet({required this.plan, super.key});

  final TodayFivePlan plan;

  @override
  ConsumerState<TodayFiveSessionSheet> createState() =>
      _TodayFiveSessionSheetState();
}

class _TodayFiveSessionSheetState extends ConsumerState<TodayFiveSessionSheet> {
  late final DateTime _startedAt;
  late final TodayFiveBlindRecallRecorder _recorder;
  late List<TodayFiveItem> _items;
  int _index = 0;
  TodayFivePracticeMode _mode = TodayFivePracticeMode.speaking;
  TodayFiveSummary? _summary;

  bool _isRevealed = false;
  bool _hintUsed = false;
  bool _recorded = false;
  bool _revealReported = false;
  bool _isRecording = false;
  bool _micUnavailable = false;
  bool _isPlayingTake = false;

  String _analyticsMode(TodayFivePracticeMode mode) =>
      mode == TodayFivePracticeMode.listenOnly
      ? AnalyticsEvents.modeListenOnly
      : AnalyticsEvents.modeSpeaking;

  bool _isBlindActiveFor(TodayFiveItem item) =>
      item.blindRecallEligible &&
      item.sourceKind != null &&
      item.secondaryText != null &&
      item.secondaryText!.trim().isNotEmpty &&
      _mode != TodayFivePracticeMode.listenOnly;

  @override
  void initState() {
    super.initState();
    _startedAt = DateTime.now();
    _items = List<TodayFiveItem>.of(widget.plan.items);
    _recorder = TodayFiveBlindRecallRecorder(
      micFactory: ref.read(micCaptureSessionFactoryProvider),
      resolveCaptureDir: ref.read(todayFiveCaptureDirProvider),
      readPreviewPlayer: () => ref.read(recordingPreviewPlayerProvider),
      onPlayingChanged: (playing) {
        if (!mounted || _isPlayingTake == playing) return;
        setState(() => _isPlayingTake = playing);
      },
    );
    logTodayFiveEvent(
      'today5min_started',
      itemCount: _items.length,
      mode: _mode,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(analyticsProvider)
          .capture(
            AnalyticsEvents.todayFiveMinStarted,
            properties: AnalyticsEvents.todayFiveMinStartedProps(
              itemCount: _items.length,
              mode: _analyticsMode(_mode),
            ),
          );
    });
  }

  @override
  void dispose() {
    _recorder.dispose();
    super.dispose();
  }

  void _resetBlindAttemptState() {
    _isRevealed = false;
    _hintUsed = false;
    _recorded = false;
    _revealReported = false;
    _isRecording = false;
    _micUnavailable = false;
    _isPlayingTake = false;
  }

  void _handleHint(TodayFiveItem item) {
    final sourceKind = item.sourceKind;
    if (_hintUsed || sourceKind == null) return;
    setState(() => _hintUsed = true);
    logTodayFiveEvent(
      'today5min_blind_recall_hint_used',
      sourceKind: sourceKind,
    );
    ref
        .read(analyticsProvider)
        .capture(
          AnalyticsEvents.todayFiveMinBlindRecallHintUsed,
          properties: AnalyticsEvents.todayFiveMinBlindRecallHintUsedProps(
            sourceKind: sourceKind.wireName,
          ),
        );
  }

  void _revealBlind(TodayFiveItem item, String method) {
    final sourceKind = item.sourceKind;
    if (!_revealReported && sourceKind != null) {
      _revealReported = true;
      logTodayFiveEvent(
        'today5min_blind_recall_revealed',
        sourceKind: sourceKind,
        method: method,
        usedHint: _hintUsed,
      );
      ref
          .read(analyticsProvider)
          .capture(
            AnalyticsEvents.todayFiveMinBlindRecallRevealed,
            properties: AnalyticsEvents.todayFiveMinBlindRecallRevealedProps(
              sourceKind: sourceKind.wireName,
              method: method,
              usedHint: _hintUsed,
            ),
          );
    }
    if (!mounted) return;
    setState(() => _isRevealed = true);
  }

  Future<void> _toggleRecord(TodayFiveItem item) async {
    if (_isRecording) {
      final stopped = await _recorder.stopCapture();
      if (!mounted || !stopped) return;
      setState(() {
        _isRecording = false;
        _recorded = true;
      });
      _revealBlind(item, AnalyticsEvents.revealMethodRecord);
      return;
    }
    setState(() => _micUnavailable = false);
    final result = await _recorder.startCapture();
    if (!mounted) return;
    if (result.started) {
      setState(() => _isRecording = true);
    } else if (result.micUnavailable) {
      setState(() {
        _isRecording = false;
        _micUnavailable = true;
      });
    }
  }

  Future<void> _togglePlayTake() async {
    if (_isPlayingTake) {
      await _recorder.stopPreview();
      return;
    }
    final playing = await _recorder.playTake();
    if (!mounted) return;
    setState(() => _isPlayingTake = playing);
  }

  void _captureBlindCompleted(TodayFiveItem item, String outcome) {
    final sourceKind = item.sourceKind;
    if (sourceKind == null) return;
    logTodayFiveEvent(
      'today5min_blind_recall_completed',
      sourceKind: sourceKind,
      outcome: outcome,
      usedHint: _hintUsed,
      recorded: _recorded,
    );
    ref
        .read(analyticsProvider)
        .capture(
          AnalyticsEvents.todayFiveMinBlindRecallCompleted,
          properties: AnalyticsEvents.todayFiveMinBlindRecallCompletedProps(
            sourceKind: sourceKind.wireName,
            outcome: outcome,
            usedHint: _hintUsed,
            recorded: _recorded,
          ),
        );
  }

  void _handleRetry(TodayFiveItem item) {
    _captureBlindCompleted(item, AnalyticsEvents.blindRecallOutcomeRetry);
    unawaited(_recorder.discard());
    setState(_resetBlindAttemptState);
  }

  void _handleRemembered(TodayFiveItem item) {
    _captureBlindCompleted(item, AnalyticsEvents.blindRecallOutcomeRemembered);
    _recordAndAdvance(
      _recorded ? TodayFiveOutcome.completed : TodayFiveOutcome.listened,
    );
  }

  void _handleModeChanged(TodayFivePracticeMode nextMode) {
    if (nextMode == TodayFivePracticeMode.listenOnly && _isRecording) {
      unawaited(_recorder.discard());
      setState(() {
        _mode = nextMode;
        _isRecording = false;
      });
      return;
    }
    setState(() => _mode = nextMode);
  }

  void _recordAndAdvance(TodayFiveOutcome outcome) {
    unawaited(_recorder.discard());
    final updated = List<TodayFiveItem>.of(_items);
    updated[_index] = updated[_index].copyWith(outcome: outcome);
    final nextIndex = _index + 1;
    if (nextIndex >= updated.length) {
      final elapsed = DateTime.now().difference(_startedAt).inSeconds;
      final summary = TodayFiveSummary.fromItems(
        updated,
        elapsedSeconds: elapsed,
        mode: _mode,
      );
      logTodayFiveEvent(
        'today5min_completed',
        itemCount: summary.totalCount,
        itemsCompleted: summary.completedCount + summary.listenedCount,
        durationSeconds: summary.elapsedSeconds,
        mode: _mode,
      );
      ref
          .read(analyticsProvider)
          .capture(
            AnalyticsEvents.todayFiveMinCompleted,
            properties: AnalyticsEvents.todayFiveMinCompletedProps(
              durationSeconds: summary.elapsedSeconds,
              itemsCompleted: summary.completedCount + summary.listenedCount,
              mode: _analyticsMode(_mode),
            ),
          );
      setState(() {
        _resetBlindAttemptState();
        _items = updated;
        _summary = summary;
      });
      return;
    }
    setState(() {
      _resetBlindAttemptState();
      _items = updated;
      _index = nextIndex;
    });
  }

  void _openSource(BuildContext context, TodayFiveItem item) {
    unawaited(_recorder.discard());
    Navigator.of(context).pop(item);
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final currentItem = _items[_index];
    final isBlindActive = _isBlindActiveFor(currentItem);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(t.space20, 0, t.space20, t.space20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PaddedSheetDragHandle(),
            if (_summary case final summary?)
              TodayFiveSummaryView(
                summary: summary,
                onDone: () => Navigator.of(context).pop(),
              )
            else
              TodayFiveStepView(
                item: currentItem,
                stepIndex: _index,
                totalSteps: _items.length,
                mode: _mode,
                isBlindActive: isBlindActive,
                isBlindRevealed: _isRevealed,
                hintUsed: _hintUsed,
                isRecording: _isRecording,
                micUnavailable: _micUnavailable,
                hasRecordedTake: _recorder.hasTake,
                isPlayingTake: _isPlayingTake,
                onModeChanged: _handleModeChanged,
                onHint: () => _handleHint(currentItem),
                onToggleRecord: () => unawaited(_toggleRecord(currentItem)),
                onPeek: () =>
                    _revealBlind(currentItem, AnalyticsEvents.revealMethodPeek),
                onTogglePlayTake: () => unawaited(_togglePlayTake()),
                onRetry: () => _handleRetry(currentItem),
                onRemembered: () => _handleRemembered(currentItem),
                onOpenSource: () => _openSource(context, currentItem),
                onRecordAndAdvance: _recordAndAdvance,
                onClose: () => Navigator.of(context).pop(),
              ),
          ],
        ),
      ),
    );
  }
}
