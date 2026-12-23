/// Stepped modal sheet for Home "Today's 5 minutes" v1 practice sessions.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/routing/player_navigation.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_switch.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_drag_handle.dart';
import 'package:enjoy_player/features/player/domain/player_launch_request.dart';
import 'package:enjoy_player/features/sample/application/starter_sample_launcher.dart';
import 'package:enjoy_player/features/today_five/application/today_five_provider.dart';
import 'package:enjoy_player/features/today_five/domain/today_five_plan.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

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

  String _slotLabel(AppLocalizations l10n, TodayFiveSlotKind slot) =>
      switch (slot) {
        TodayFiveSlotKind.yesterday => l10n.todayFiveSlotYesterday,
        TodayFiveSlotKind.struggle => l10n.todayFiveSlotStruggle,
        TodayFiveSlotKind.fresh => l10n.todayFiveSlotFresh,
        TodayFiveSlotKind.sampleFallback => l10n.todayFiveSlotSample,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(t.space20, 0, t.space20, t.space20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PaddedSheetDragHandle(),
            if (_summary case final summary?)
              _TodayFiveSummaryView(
                summary: summary,
                onDone: () => Navigator.of(context).pop(),
              )
            else ...[
              Builder(
                builder: (context) {
                  final item = _items[_index];
                  final isListenOnly =
                      _mode == TodayFivePracticeMode.listenOnly;
                  final canOpenSource =
                      item.isSample ||
                      item.mediaId != null ||
                      item.craftEntryId != null;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Text(
                            l10n.todayFiveStepProgress(
                              _index + 1,
                              _items.length,
                            ),
                            style: enjoyMonoStyle(
                              context,
                              size: 12.5,
                              weight: FontWeight.w600,
                              color: t.ink2,
                            ),
                          ),
                          SizedBox(width: t.space8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: ShapeDecoration(
                              color: item.slot == TodayFiveSlotKind.struggle
                                  ? t.youSoft
                                  : t.brandSoft,
                              shape: const StadiumBorder(),
                            ),
                            child: Text(
                              _slotLabel(l10n, item.slot),
                              style: tt.labelSmall?.copyWith(
                                color: item.slot == TodayFiveSlotKind.struggle
                                    ? t.youInk
                                    : t.brandInk,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const Spacer(),
                          EnjoyIconButton(
                            icon: EnjoyIcons.close,
                            tooltip: MaterialLocalizations.of(
                              context,
                            ).closeButtonLabel,
                            variant: EnjoyButtonVariant.ghost,
                            size: 36,
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                      SizedBox(height: t.space12),
                      Row(
                        children: [
                          Icon(
                            EnjoyIcons.headphones,
                            size: 16,
                            color: isListenOnly ? t.originalInk : t.ink3,
                          ),
                          SizedBox(width: t.space8),
                          Expanded(
                            child: Text(
                              l10n.todayFiveListenOnlyToggle,
                              style: tt.bodySmall?.copyWith(
                                fontSize: 13,
                                color: isListenOnly ? t.originalInk : t.ink2,
                              ),
                            ),
                          ),
                          Semantics(
                            label: l10n.todayFiveListenOnlyToggle,
                            child: EnjoySwitch(
                              key: const ValueKey<String>(
                                'today-five-listen-only',
                              ),
                              value: isListenOnly,
                              onChanged: (enabled) => setState(() {
                                _mode = enabled
                                    ? TodayFivePracticeMode.listenOnly
                                    : TodayFivePracticeMode.speaking;
                              }),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: t.space12),
                      EnjoyCard(
                        color: isListenOnly ? t.originalSoft : t.paper,
                        elevated: false,
                        child: Padding(
                          padding: EdgeInsets.all(t.space20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                item.text,
                                style: enjoyDisplayStyle(
                                  context,
                                  size: 22,
                                  color: t.ink,
                                  height: 1.4,
                                ),
                              ),
                              if (item.secondaryText case final secondary?) ...[
                                SizedBox(height: t.space12),
                                Text(
                                  secondary,
                                  style: tt.bodyMedium?.copyWith(color: t.ink2),
                                ),
                              ],
                              if (item.sourceLabel case final label?) ...[
                                SizedBox(height: t.space12),
                                Text(
                                  label,
                                  style: tt.bodySmall?.copyWith(color: t.ink3),
                                ),
                              ],
                              if (item.score case final score?) ...[
                                SizedBox(height: t.space12),
                                Text(
                                  l10n.todayFivePreviousScore(score.round()),
                                  style: enjoyMonoStyle(
                                    context,
                                    size: 12.5,
                                    weight: FontWeight.w600,
                                    color: t.ink2,
                                  ),
                                ),
                              ],
                              if (canOpenSource) ...[
                                SizedBox(height: t.space16),
                                EnjoyButton.secondary(
                                  key: const ValueKey<String>(
                                    'today-five-open-source',
                                  ),
                                  size: EnjoyButtonSize.small,
                                  icon: item.craftEntryId != null
                                      ? EnjoyIcons.sparkle
                                      : EnjoyIcons.playCircle,
                                  onPressed: () => _openSource(context, item),
                                  child: Text(
                                    item.isSample
                                        ? l10n.todayFiveOpenSample
                                        : item.craftEntryId != null
                                        ? l10n.todayFiveOpenInCraft
                                        : l10n.todayFiveOpenInPlayer,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      SizedBox(height: t.space16),
                      Text(
                        isListenOnly
                            ? l10n.todayFiveListenOnlyHint
                            : l10n.todayFiveSpeakingHint,
                        style: tt.bodySmall?.copyWith(color: t.ink3),
                      ),
                      SizedBox(height: t.space16),
                      Row(
                        children: [
                          EnjoyButton.ghost(
                            key: const ValueKey<String>('today-five-skip'),
                            onPressed: () =>
                                _recordAndAdvance(TodayFiveOutcome.skipped),
                            child: Text(l10n.todayFiveSkipAction),
                          ),
                          const Spacer(),
                          EnjoyButton.brand(
                            key: const ValueKey<String>('today-five-next'),
                            icon: isListenOnly
                                ? EnjoyIcons.headphones
                                : EnjoyIcons.check,
                            onPressed: () => _recordAndAdvance(
                              isListenOnly
                                  ? TodayFiveOutcome.listened
                                  : TodayFiveOutcome.completed,
                            ),
                            child: Text(
                              isListenOnly
                                  ? l10n.todayFiveMarkListenedAction
                                  : l10n.todayFiveMarkDoneAction,
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TodayFiveSummaryView extends StatelessWidget {
  const _TodayFiveSummaryView({required this.summary, required this.onDone});

  final TodayFiveSummary summary;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final mins = summary.elapsedSeconds ~/ 60;
    final secs = summary.elapsedSeconds % 60;
    final elapsedText = mins > 0
        ? '${mins}m ${secs.toString().padLeft(2, '0')}s'
        : '${secs}s';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: t.brandSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(
              EnjoyIcons.checkCircleFill,
              size: 28,
              color: t.brandInk,
            ),
          ),
        ),
        SizedBox(height: t.space12),
        Text(
          l10n.todayFiveSummaryTitle,
          textAlign: TextAlign.center,
          style: enjoyDisplayStyle(context, size: 24, color: t.ink),
        ),
        SizedBox(height: t.space8),
        Text(
          l10n.todayFiveSummarySubtitle(elapsedText),
          textAlign: TextAlign.center,
          style: tt.bodySmall?.copyWith(color: t.ink2),
        ),
        SizedBox(height: t.space20),
        Row(
          children: [
            Expanded(
              child: _SummaryMetric(
                label: l10n.todayFiveSummaryPracticed,
                value: summary.completedCount,
              ),
            ),
            SizedBox(width: t.space8),
            Expanded(
              child: _SummaryMetric(
                label: l10n.todayFiveSummaryListened,
                value: summary.listenedCount,
              ),
            ),
            SizedBox(width: t.space8),
            Expanded(
              child: _SummaryMetric(
                label: l10n.todayFiveSummarySkipped,
                value: summary.skippedCount,
              ),
            ),
          ],
        ),
        SizedBox(height: t.space20),
        EnjoyButton.brand(
          key: const ValueKey<String>('today-five-summary-done'),
          expand: true,
          onPressed: onDone,
          child: Text(l10n.todayFiveSummaryDoneAction),
        ),
      ],
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    return EnjoyCard(
      elevated: false,
      color: t.sunk,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: t.space12,
          vertical: t.space12,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$value',
              style: enjoyDisplayStyle(context, size: 24, color: t.ink),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tt.bodySmall?.copyWith(color: t.ink2),
            ),
          ],
        ),
      ),
    );
  }
}
