/// Home entry card for "Today's 5 minutes" v1 behind one primary CTA.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/features/today_five/application/today_five_provider.dart';
import 'package:enjoy_player/features/today_five/domain/today_five_plan.dart';
import 'package:enjoy_player/features/today_five/presentation/today_five_session_sheet.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class TodayFiveCard extends ConsumerStatefulWidget {
  const TodayFiveCard({super.key});

  @override
  ConsumerState<TodayFiveCard> createState() => _TodayFiveCardState();
}

class _TodayFiveCardState extends ConsumerState<TodayFiveCard> {
  int? _exposedDateKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final plan = ref.read(todayFivePlanProvider).asData?.value;
      if (plan != null && !plan.isEmpty) {
        _logExposedOnce(plan);
      }
    });
  }

  void _logExposedOnce(TodayFivePlan plan) {
    if (_exposedDateKey == plan.dateKey) return;
    _exposedDateKey = plan.dateKey;
    logTodayFiveEvent('today5min_exposed', itemCount: plan.items.length);
    ref
        .read(analyticsProvider)
        .capture(
          AnalyticsEvents.todayFiveMinExposed,
          properties: AnalyticsEvents.todayFiveMinExposedProps(
            itemCount: plan.items.length,
          ),
        );
  }

  String _compositionLabel(AppLocalizations l10n, TodayFivePlan plan) {
    final yesterday = plan.countForSlot(TodayFiveSlotKind.yesterday);
    final struggle = plan.countForSlot(TodayFiveSlotKind.struggle);
    final fresh = plan.countForSlot(TodayFiveSlotKind.fresh);
    final sample = plan.countForSlot(TodayFiveSlotKind.sampleFallback);
    final parts = <String>[
      if (yesterday > 0) l10n.todayFiveMixYesterday(yesterday),
      if (struggle > 0) l10n.todayFiveMixStruggle(struggle),
      if (fresh > 0) l10n.todayFiveMixFresh(fresh),
      if (sample > 0) l10n.todayFiveMixSample(sample),
    ];
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<TodayFivePlan>>(todayFivePlanProvider, (_, next) {
      final plan = next.asData?.value;
      if (plan != null && !plan.isEmpty) {
        _logExposedOnce(plan);
      }
    });
    final planAsync = ref.watch(todayFivePlanProvider);
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;

    return planAsync.when(
      skipLoadingOnReload: true,
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (plan) {
        if (plan.isEmpty) return const SizedBox.shrink();
        final subtitle =
            plan.usedSampleFallback &&
                plan.countForSlot(TodayFiveSlotKind.sampleFallback) ==
                    plan.items.length
            ? l10n.todayFiveSampleFallbackHint
            : _compositionLabel(l10n, plan);

        return EnjoyCard(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: EnjoyOverline(
                        l10n.todayFiveOverline,
                        color: t.brandInk,
                      ),
                    ),
                    Text(
                      l10n.todayFiveLineCount(plan.items.length),
                      style: enjoyMonoStyle(
                        context,
                        size: 12,
                        weight: FontWeight.w600,
                        color: t.ink3,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.todayFiveTitle,
                  style: enjoyDisplayStyle(context, size: 22, color: t.ink),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: tt.bodySmall?.copyWith(fontSize: 13, color: t.ink2),
                ),
                const SizedBox(height: 16),
                EnjoyButton.brand(
                  key: const ValueKey<String>('today-five-cta'),
                  icon: EnjoyIcons.play,
                  onPressed: () =>
                      unawaited(showTodayFiveSession(context, ref, plan)),
                  child: Text(l10n.todayFiveStartAction),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
