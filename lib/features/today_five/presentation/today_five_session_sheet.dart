/// Stepped modal sheet for Home "Today's 5 minutes" v1 practice sessions.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/routing/player_navigation.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_drag_handle.dart';
import 'package:enjoy_player/features/player/domain/player_launch_request.dart';
import 'package:enjoy_player/features/sample/presentation/starter_sample_actions.dart';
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
  late List<TodayFiveItem> _items;
  int _index = 0;
  TodayFivePracticeMode _mode = TodayFivePracticeMode.speaking;
  TodayFiveSummary? _summary;

  String _analyticsMode(TodayFivePracticeMode mode) =>
      mode == TodayFivePracticeMode.listenOnly
      ? AnalyticsEvents.modeListenOnly
      : AnalyticsEvents.modeSpeaking;

  @override
  void initState() {
    super.initState();
    _startedAt = DateTime.now();
    _items = List<TodayFiveItem>.of(widget.plan.items);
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

  void _recordAndAdvance(TodayFiveOutcome outcome) {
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
        _items = updated;
        _summary = summary;
      });
      return;
    }
    setState(() {
      _items = updated;
      _index = nextIndex;
    });
  }

  void _openSource(BuildContext context, TodayFiveItem item) {
    Navigator.of(context).pop(item);
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);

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
                item: _items[_index],
                stepIndex: _index,
                totalSteps: _items.length,
                mode: _mode,
                onModeChanged: (nextMode) => setState(() => _mode = nextMode),
                onOpenSource: () => _openSource(context, _items[_index]),
                onRecordAndAdvance: _recordAndAdvance,
                onClose: () => Navigator.of(context).pop(),
              ),
          ],
        ),
      ),
    );
  }
}
