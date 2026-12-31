/// Stepped modal sheet for Home "Today's 5 minutes" practice sessions.
library;

import 'dart:async';

import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/audio/mic_capture_session.dart';
import 'package:enjoy_player/core/audio/recording_preview_player_provider.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_drag_handle.dart';
import 'package:enjoy_player/features/pronounce/application/pronounce_playback_controller.dart';
import 'package:enjoy_player/features/pronounce/domain/pronounce_target.dart';
import 'package:enjoy_player/features/today_five/application/today_five_blind_recall_recorder.dart';
import 'package:enjoy_player/features/today_five/application/today_five_provider.dart';
import 'package:enjoy_player/features/today_five/domain/today_five_plan.dart';
import 'package:enjoy_player/features/today_five/presentation/today_five_original_audio.dart';
import 'package:enjoy_player/features/today_five/presentation/today_five_session_views.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

Future<void> showTodayFiveSession(
  BuildContext context,
  WidgetRef ref,
  TodayFivePlan plan,
) async {
  final selected = await showEnjoyAdaptiveSheet<TodayFiveItem?>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => TodayFiveSessionSheet(plan: plan),
  );
  if (selected == null || !context.mounted) return;
  await openTodayFiveSource(context, ref, selected);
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
  late final TodayFiveOriginalAudioPlayer _originalAudio;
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
  bool _isLoadingSampleOriginal = false;
  bool _isPlayingSampleOriginal = false;

  DateTime? _recordingStartedAt;
  Duration _recordingElapsed = Duration.zero;
  Timer? _recordingTimer;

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
    final captureDir = ref.read(todayFiveCaptureDirProvider);
    _recorder = TodayFiveBlindRecallRecorder(
      micFactory: ref.read(micCaptureSessionFactoryProvider),
      resolveCaptureDir: captureDir,
      readPreviewPlayer: () => ref.read(recordingPreviewPlayerProvider),
      onPlayingChanged: (playing) {
        if (!mounted || _isPlayingTake == playing) return;
        setState(() => _isPlayingTake = playing);
      },
    );
    _originalAudio = createTodayFiveOriginalAudioPlayer(
      ref,
      readPreviewPlayer: () => ref.read(recordingPreviewPlayerProvider),
      resolveCaptureDir: captureDir,
      onSampleStateChanged: ({required loading, required playing}) {
        if (!mounted) return;
        setState(() {
          _isLoadingSampleOriginal = loading;
          _isPlayingSampleOriginal = playing;
        });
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
    _stopRecordingTimer();
    _originalAudio.dispose();
    _recorder.dispose();
    super.dispose();
  }

  void _startRecordingTimer() {
    _stopRecordingTimer();
    _recordingStartedAt = DateTime.now();
    _recordingElapsed = Duration.zero;
    _recordingTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted || !_isRecording || _recordingStartedAt == null) return;
      final next = DateTime.now().difference(_recordingStartedAt!);
      if (next.inSeconds != _recordingElapsed.inSeconds) {
        setState(() => _recordingElapsed = next);
      }
    });
  }

  void _stopRecordingTimer() {
    _recordingTimer?.cancel();
    _recordingTimer = null;
    _recordingStartedAt = null;
  }

  void _resetBlindAttemptState() {
    _stopRecordingTimer();
    _isRevealed = false;
    _hintUsed = false;
    _recorded = false;
    _revealReported = false;
    _isRecording = false;
    _recordingElapsed = Duration.zero;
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

  Future<void> _handlePeek(TodayFiveItem item) async {
    if (_isRecording) {
      _stopRecordingTimer();
      await _recorder.discard();
      if (!mounted) return;
      setState(() {
        _isRecording = false;
        _recordingElapsed = Duration.zero;
      });
    }
    _revealBlind(item, AnalyticsEvents.revealMethodPeek);
  }

  Future<void> _toggleRecord(TodayFiveItem item) async {
    if (_isRecording) {
      _stopRecordingTimer();
      final stopped = await _recorder.stopCapture();
      if (!mounted || !stopped) return;
      setState(() {
        _isRecording = false;
        _recordingElapsed = Duration.zero;
        _recorded = true;
      });
      _revealBlind(item, AnalyticsEvents.revealMethodRecord);
      return;
    }
    await _originalAudio.stopAll();
    if (!mounted) return;
    setState(() => _micUnavailable = false);
    final result = await _recorder.startCapture();
    if (!mounted) return;
    if (result.started) {
      _startRecordingTimer();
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
    await _originalAudio.stopAll();
    if (!mounted) return;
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
    unawaited(_originalAudio.stopAll());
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
      _stopRecordingTimer();
      unawaited(_recorder.discard());
      setState(() {
        _mode = nextMode;
        _isRecording = false;
        _recordingElapsed = Duration.zero;
      });
      return;
    }
    setState(() => _mode = nextMode);
  }

  void _recordAndAdvance(TodayFiveOutcome outcome) {
    unawaited(_originalAudio.stopAll());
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
    unawaited(_originalAudio.stopAll());
    unawaited(_recorder.discard());
    Navigator.of(context).pop(item);
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final size = MediaQuery.sizeOf(context);
    final compact = size.width < t.breakpointCompact;
    final maxHeight = size.height * 0.88;
    final currentItem = _items[_index];
    final isBlindActive = _isBlindActiveFor(currentItem);
    final learningLang = ref.watch(
      appPreferencesCtrlProvider.select(
        (a) => a.asData?.value.effectiveLearningLanguage ?? 'en-US',
      ),
    );
    final pronounceState = ref.watch(pronouncePlaybackControllerProvider);
    final pronounceTarget = PronounceTarget.tryCreate(
      text: currentItem.text,
      localeTag: learningLang,
      surfaceId: PronounceSurfaceId.flashcard,
    );
    final canPlayOriginal = currentItem.isSample || pronounceTarget != null;
    final isLoadingOriginal =
        _isLoadingSampleOriginal ||
        (pronounceTarget != null &&
            pronounceState.isLoadingFor(pronounceTarget));
    final isPlayingOriginal =
        _isPlayingSampleOriginal ||
        (pronounceTarget != null &&
            pronounceState.isPlayingFor(pronounceTarget));

    final content = Padding(
      padding: compact
          ? EdgeInsets.fromLTRB(t.space20, 0, t.space20, t.space20)
          : EdgeInsets.all(t.space24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (compact) const PaddedSheetDragHandle(),
          Flexible(
            child: _summary != null
                ? SingleChildScrollView(
                    child: TodayFiveSummaryView(
                      summary: _summary!,
                      onDone: () => Navigator.of(context).pop(),
                    ),
                  )
                : TodayFiveStepView(
                    item: currentItem,
                    stepIndex: _index,
                    totalSteps: _items.length,
                    mode: _mode,
                    isBlindActive: isBlindActive,
                    isBlindRevealed: _isRevealed,
                    hintUsed: _hintUsed,
                    isRecording: _isRecording,
                    recordingElapsed: _recordingElapsed,
                    micUnavailable: _micUnavailable,
                    hasRecordedTake: _recorder.hasTake,
                    isPlayingTake: _isPlayingTake,
                    isPlayingOriginal: isPlayingOriginal,
                    isLoadingOriginal: isLoadingOriginal,
                    onModeChanged: _handleModeChanged,
                    onHint: () => _handleHint(currentItem),
                    onToggleRecord: () => unawaited(_toggleRecord(currentItem)),
                    onPeek: () => unawaited(_handlePeek(currentItem)),
                    onTogglePlayTake: () => unawaited(_togglePlayTake()),
                    onTogglePlayOriginal: canPlayOriginal
                        ? () => unawaited(
                            _originalAudio.toggle(
                              context: context,
                              item: currentItem,
                              learningLang: learningLang,
                              stopTakePreview: _recorder.stopPreview,
                            ),
                          )
                        : null,
                    onRetry: () => _handleRetry(currentItem),
                    onRemembered: () => _handleRemembered(currentItem),
                    onOpenSource: () => _openSource(context, currentItem),
                    onRecordAndAdvance: _recordAndAdvance,
                    onClose: () => Navigator.of(context).pop(),
                  ),
          ),
        ],
      ),
    );

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: compact ? SafeArea(top: false, child: content) : content,
    );
  }
}
