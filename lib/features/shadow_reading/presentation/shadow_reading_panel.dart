/// Shadow-reading stack below echo segment — mirrors web `ShadowReadingPanel`.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/echo/echo_region_key.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/features/hotkeys/presentation/hotkey_tooltip_label.dart';
import 'package:enjoy_player/features/player/application/media_analysis_input_provider.dart';
import 'package:enjoy_player/features/player/application/player_margin_provider.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_margin.dart';
import 'package:enjoy_player/features/shadow_reading/application/echo_practice_session.dart';
import 'package:enjoy_player/features/shadow_reading/application/shadow_take_providers.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/recording_assessment_flow.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/widgets/shadow_idle_panel_column.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/widgets/shadow_recording_live.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/widgets/shadow_takes_in_loop_row.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/widgets/shadow_takes_list_panel.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class ShadowReadingPanel extends ConsumerStatefulWidget {
  const ShadowReadingPanel({
    required this.mediaId,
    required this.targetType,
    required this.language,
    required this.startSec,
    required this.endSec,
    required this.referenceText,
    required this.echoActive,
    this.showLiveProgress = false,
    this.takesRowInLoop = false,
    this.analyticsSurface = AnalyticsEvents.surfaceShadowReading,
    this.dictate = false,
    super.key,
  });

  final String mediaId;
  final String targetType;
  final String language;
  final double startSec;
  final double endSec;
  final String referenceText;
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

  EchoRegionKey get _regionKey => EchoRegionKey.fromSeconds(
    targetType: widget.targetType,
    targetId: widget.mediaId,
    referenceText: widget.referenceText,
    language: widget.language,
    startSec: widget.startSec,
    endSec: widget.endSec,
  );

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
    if (oldWidget.mediaId != widget.mediaId ||
        oldWidget.targetType != widget.targetType ||
        oldWidget.language != widget.language ||
        oldWidget.startSec != widget.startSec ||
        oldWidget.endSec != widget.endSec ||
        oldWidget.referenceText != widget.referenceText ||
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

  void _showNotice(
    BuildContext context,
    AppLocalizations l10n,
    EchoPracticeNotice notice,
  ) {
    switch (notice.kind) {
      case EchoPracticeNoticeKind.micDenied:
        AppNotice.warning(context, l10n.shadowRecordingMicDenied);
      case EchoPracticeNoticeKind.silentTake:
        AppNotice.warning(context, l10n.shadowRecordingSilentWarning);
      case EchoPracticeNoticeKind.fileNotFound:
        AppNotice.error(context, l10n.shadowRecordingFileNotFound);
      case EchoPracticeNoticeKind.saveFailed:
        AppNotice.error(
          context,
          l10n.shadowRecordingSaveFailed(notice.detail ?? ''),
        );
      case EchoPracticeNoticeKind.playbackFailed:
        AppNotice.error(context, l10n.shadowRecordingPlaybackFailed);
    }
  }

  Future<void> _onAssessmentRequested(AppLocalizations l10n) async {
    if (!mounted || !widget.echoActive) return;
    final sel = await _session.fetchSelectedTake();
    if (!mounted || sel == null) return;
    await triggerRecordingAssessment(
      context: context,
      ref: ref,
      l10n: l10n,
      row: sel,
      marginWhenWide: true,
    );
  }

  Future<void> _openTakesList() async {
    final l10n = AppLocalizations.of(context)!;
    Widget panel(VoidCallback close) => ShadowTakesListPanel(
      query: _regionQuery,
      onClose: close,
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
        builder: (sheetContext) =>
            panel(() => Navigator.of(sheetContext).pop()),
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
        _showNotice(context, l10n, next.notice);
      },
    );
    ref.listen<int>(
      echoPracticeSessionProvider.select((s) => s.assessmentRequestTick),
      (prev, next) {
        if (prev == next) return;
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
        .watch(mediaAnalysisInputProvider(widget.mediaId))
        .valueOrNull;
    final recordings = ref.watch(echoRegionRecordingsProvider(_regionQuery));

    return StreamBuilder(
      stream: recordings,
      builder: (context, recSnap) {
        final list = recSnap.data ?? [];
        final sel = resolveSelectedTake(list, sessionUi.selectedTakeId);

        if (sessionUi.isLiveRecording && widget.takesRowInLoop) {
          return const SizedBox.shrink();
        }

        if (widget.takesRowInLoop) {
          return ShadowTakesInLoopRow(
            takes: list,
            selected: sel,
            mediaPath: mediaPath,
            startSec: widget.startSec,
            endSec: widget.endSec,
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
          final targetSec = (widget.endSec - widget.startSec).clamp(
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
          mediaId: widget.mediaId,
          echoActive: widget.echoActive,
          mediaPath: mediaPath,
          startSec: widget.startSec,
          endSec: widget.endSec,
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
