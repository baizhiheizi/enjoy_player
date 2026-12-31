/// Shadow-reading stack below echo segment — mirrors web `ShadowReadingPanel`.
library;

import 'dart:async';

import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/echo/echo_region_key.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/hotkeys/presentation/hotkey_tooltip_label.dart';
import 'package:enjoy_player/features/player/application/media_analysis_input_provider.dart';
import 'package:enjoy_player/features/player/application/player_margin_provider.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_margin.dart';
import 'package:enjoy_player/features/shadow_reading/application/echo_practice_session.dart';
import 'package:enjoy_player/features/shadow_reading/application/shadow_take_providers.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/echo_practice_notice_presenter.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/recording_assessment_flow.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/widgets/shadow_idle_panel_column.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/widgets/shadow_recording_live.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/widgets/shadow_take_bits.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/widgets/shadow_takes_in_loop_row.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/widgets/shadow_takes_list_panel.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class ShadowReadingPanel extends ConsumerStatefulWidget {
  const ShadowReadingPanel({
    required this.region,
    required this.echoActive,
    this.showLiveProgress = false,
    this.takesRowInLoop = false,
    this.analyticsSurface = AnalyticsEvents.surfaceShadowReading,
    this.dictate = false,
    super.key,
  });

  final EchoRegionKey region;
  final bool echoActive;
  final bool dictate;

  /// Whether the pitch contour tracks the live player position.
  final bool showLiveProgress;

  /// Player-embed presentation: takes render as a chip strip under the loop
  /// instead of the vocabulary toolbar row.
  final bool takesRowInLoop;

  /// Analytics `surface` tag.
  final String analyticsSurface;

  @override
  ConsumerState<ShadowReadingPanel> createState() => _ShadowReadingPanelState();
}

class _ShadowReadingPanelState extends ConsumerState<ShadowReadingPanel> {
  final Object _targetToken = Object();
  late final EchoPracticeSession _session;
  bool _bindScheduled = false;

  EchoRegionKey get _regionKey => widget.region;
  EchoRegionRecordingsQuery get _regionQuery =>
      EchoRegionRecordingsQuery.of(_regionKey);

  @override
  void initState() {
    super.initState();
    _session = ref.read(echoPracticeSessionProvider.notifier);
    _scheduleBindTarget();
  }

  @override
  void didUpdateWidget(covariant ShadowReadingPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.region != widget.region ||
        oldWidget.echoActive != widget.echoActive ||
        oldWidget.dictate != widget.dictate ||
        oldWidget.analyticsSurface != widget.analyticsSurface ||
        oldWidget.takesRowInLoop != widget.takesRowInLoop) {
      _scheduleBindTarget();
    }
  }

  @override
  void dispose() {
    final session = _session;
    final token = _targetToken;
    unawaited(Future.microtask(() => session.releaseTarget(token)));
    super.dispose();
  }

  void _scheduleBindTarget() {
    if (_bindScheduled) return;
    _bindScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bindScheduled = false;
      if (!mounted) return;
      _session.bindTarget(
        token: _targetToken,
        region: _regionKey,
        echoActive: widget.echoActive,
        dictate: widget.dictate,
        analyticsSurface: widget.analyticsSurface,
        keepAliveWithPlayerEcho: widget.takesRowInLoop,
      );
    });
  }

  List<RecordingRow> _latestTakes = const <RecordingRow>[];

  Future<void> _onAssessmentRequested(AppLocalizations l10n) async {
    if (!mounted || !widget.echoActive) return;
    final sel = await _session.fetchSelectedTake();
    if (!mounted || sel == null) return;
    final takeNumber = _latestTakes.isNotEmpty
        ? takeNumberOf(_latestTakes, sel)
        : null;
    await triggerRecordingAssessment(
      context: context,
      ref: ref,
      l10n: l10n,
      row: sel,
      marginWhenWide: true,
      takeNumber: takeNumber,
    );
  }

  Future<void> _openTakesList() async {
    final l10n = AppLocalizations.of(context)!;
    Widget panel(
      VoidCallback close, {
      bool isSheet = false,
      ScrollController? scrollController,
    }) => ShadowTakesListPanel(
      query: _regionQuery,
      onClose: close,
      isSheet: isSheet,
      scrollController: scrollController,
      onPlayOrPause: (row) {
        final path = row.localPath;
        if (path != null && path.isNotEmpty) {
          unawaited(_session.playOrPauseTake(path));
        }
      },
      onDelete: _session.deleteTake,
    );
    final t = EnjoyThemeTokens.of(context);
    if (MediaQuery.sizeOf(context).width < t.breakpointCompact) {
      await showEnjoySheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (sheetContext) => DraggableScrollableSheet(
          initialChildSize: 0.55,
          minChildSize: 0.35,
          maxChildSize: 0.88,
          expand: false,
          builder: (_, scrollCtrl) => panel(
            () => Navigator.of(sheetContext).pop(),
            isSheet: true,
            scrollController: scrollCtrl,
          ),
        ),
      );
      return;
    }
    await openPlayerMargin(
      context,
      PlayerMarginEntry(
        id: 'takes',
        label: l10n.takesMarginTitleClick,
        echoOnly: true,
        builder: (context, close) => panel(close),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    ref.listen<({int seq, EchoPracticeNotice notice})?>(
      echoPracticeSessionProvider.select((s) => s.feedback),
      (prev, next) {
        if (next == null || next.seq == prev?.seq) return;
        if (!_session.consumeFeedback(next.seq, token: _targetToken)) return;
        showEchoPracticeNotice(context, l10n, next.notice);
      },
    );
    ref.listen<int>(
      echoPracticeSessionProvider.select((s) => s.assessmentRequestTick),
      (prev, next) {
        if (prev == next || !widget.echoActive) return;
        if (!_session.consumeAssessmentTick(next, token: _targetToken)) {
          return;
        }
        unawaited(_onAssessmentRequested(l10n));
      },
    );

    final sessionUi = ref.watch(
      echoPracticeSessionProvider.select(
        (s) => (
          selectedTakeId: s.selectedTakeId,
          pitchContourVisible: s.pitchContourVisible,
          isLiveRecording: s.phase == EchoRecordingPhase.recording,
        ),
      ),
    );
    final mediaPath = ref
        .watch(mediaAnalysisInputProvider(_regionKey.targetId))
        .value;
    final recordings = ref.watch(echoRegionRecordingsProvider(_regionQuery));

    return StreamBuilder(
      stream: recordings,
      builder: (context, recSnap) {
        final list = recSnap.data ?? [];
        _latestTakes = list;
        final sel = resolveSelectedTake(list, sessionUi.selectedTakeId);

        if (sessionUi.isLiveRecording && widget.takesRowInLoop) {
          return const SizedBox.shrink();
        }

        if (widget.takesRowInLoop) {
          return ShadowTakesInLoopRow(
            takes: list,
            selected: sel,
            mediaPath: mediaPath,
            startSec: _regionKey.startMs / 1000,
            endSec: _regionKey.endMs / 1000,
            showLiveProgress: widget.showLiveProgress,
            pitchExpanded: sessionUi.pitchContourVisible,
            onPlayOrPause: (row) {
              final path = row.localPath;
              if (path != null && path.isNotEmpty) {
                unawaited(_session.playOrPauseTake(path));
              }
            },
            onOpenList: () => unawaited(_openTakesList()),
            onTogglePitch: _session.togglePitchContour,
          );
        }

        if (sessionUi.isLiveRecording) {
          final targetSec =
              (_regionKey.endMs / 1000 - _regionKey.startMs / 1000).clamp(
                0.0,
                double.infinity,
              );
          return ShadowRecordingLive(
            targetSec: targetSec,
            echoActive: widget.echoActive,
            stopTooltip: hotkeyTooltipLabel(
              ref,
              'player.toggleRecording',
              l10n.shadowRecordingStop,
            ),
            onStop: () => unawaited(_session.toggleRecording()),
            scheme: Theme.of(context).colorScheme,
            tok: EnjoyThemeTokens.of(context),
          );
        }

        return ShadowIdlePanelColumn(
          mediaId: _regionKey.targetId,
          echoActive: widget.echoActive,
          mediaPath: mediaPath,
          startSec: _regionKey.startMs / 1000,
          endSec: _regionKey.endMs / 1000,
          showLiveProgress: widget.showLiveProgress,
          pitchExpanded: sessionUi.pitchContourVisible,
          takes: list,
          selected: sel,
          onToggleRecord: () => unawaited(_session.toggleRecording()),
          onPlayOrPause: (path) => unawaited(_session.playOrPauseTake(path)),
          onDeleteTake: (row) => unawaited(_session.deleteTake(row)),
          onChooseTake: _session.chooseTake,
          onTogglePitch: _session.togglePitchContour,
        );
      },
    );
  }
}
