import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_logo.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_stats.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_l10n.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_word_list.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

const int _kSecondsPerCard = 15;
const double vocabularyStatsSplitMinWidth = 720;
const double _kStatusLegendTwoByTwoBelow = 420;

int _vocabularyReviewMinutes(int due) =>
    due <= 0 ? 0 : (due * _kSecondsPerCard / 60).ceil();

class VocabularyStatsRow extends StatelessWidget {
  const VocabularyStatsRow({
    super.key,
    required this.stats,
    this.activeStatus,
    this.onTapDue,
    this.onSelectStatus,
  });

  final VocabularyStats stats;
  final VocabularyStatus? activeStatus;
  final VoidCallback? onTapDue;
  final ValueChanged<VocabularyStatus>? onSelectStatus;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final split = constraints.maxWidth >= vocabularyStatsSplitMinWidth;
        final statusCardWidth = split
            ? (constraints.maxWidth - 20) * (20 / 32)
            : constraints.maxWidth;
        final narrow = constraints.maxWidth < _kStatusLegendTwoByTwoBelow;
        final due = _DueCard(
          stats: stats,
          compactLogo: narrow,
          onTap: stats.due > 0 ? onTapDue : null,
        );
        final breakdown = _StatusCard(
          stats: stats,
          useGrid: statusCardWidth < _kStatusLegendTwoByTwoBelow,
          activeStatus: activeStatus,
          onSelectStatus: onSelectStatus,
        );
        if (!split) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [due, const SizedBox(height: 16), breakdown],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 12, child: due),
              const SizedBox(width: 20),
              Expanded(flex: 20, child: breakdown),
            ],
          ),
        );
      },
    );
  }
}

class _DueCard extends StatelessWidget {
  const _DueCard({required this.stats, required this.compactLogo, this.onTap});

  final VocabularyStats stats;
  final bool compactLogo;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final hasDue = stats.due > 0;

    final body = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: compactLogo ? 18 : 24,
        vertical: compactLogo ? 18 : 22,
      ),
      child: Row(
        children: [
          EnjoyLogoMark(size: compactLogo ? 52 : 76),
          SizedBox(width: compactLogo ? 16 : 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${stats.due} ',
                        style: enjoyDisplayStyle(
                          context,
                          size: compactLogo ? 36 : 44,
                          color: hasDue ? t.ink : t.ink2,
                          height: 1,
                          letterSpacing: -0.88,
                        ),
                      ),
                      TextSpan(
                        text: hasDue
                            ? l10n.vocabularyDueToday
                            : l10n.vocabularyAllCaughtUp,
                        style: tt.bodyMedium?.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: hasDue ? t.ink3 : t.scoreGood,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  hasDue
                      ? l10n.vocabularyDueEstimate(
                          _vocabularyReviewMinutes(stats.due),
                        )
                      : l10n.vocabularyNoDueItems,
                  style: tt.bodySmall?.copyWith(fontSize: 13, color: t.ink3),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return EnjoyCard(
      clip: true,
      child: onTap == null
          ? body
          : EnjoyPressable(
              onTap: onTap,
              borderRadius: BorderRadius.circular(t.radiusCard),
              semanticsLabel: l10n.vocabularyReviewDueAction(stats.due),
              child: body,
            ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.stats,
    required this.useGrid,
    this.activeStatus,
    this.onSelectStatus,
  });

  final VocabularyStats stats;
  final bool useGrid;
  final VocabularyStatus? activeStatus;
  final ValueChanged<VocabularyStatus>? onSelectStatus;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final parts = [
      (VocabularyStatus.new_, stats.newCount),
      (VocabularyStatus.learning, stats.learningCount),
      (VocabularyStatus.reviewing, stats.reviewingCount),
      (VocabularyStatus.mastered, stats.masteredCount),
    ];
    final nonZero = parts.where((p) => p.$2 > 0).toList(growable: false);
    final barSummary = [
      for (final (status, count) in parts)
        '${vocabularyStatusLabel(l10n, status)}: $count',
    ].join(', ');

    Widget cell(VocabularyStatus status, int count) {
      final selected = activeStatus == status;
      final radius = BorderRadius.circular(t.radiusControl);
      final content = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: vocabularyStatusColor(t, status),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    vocabularyStatusLabel(l10n, status),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tt.bodySmall?.copyWith(
                      fontSize: 12.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      color: selected ? t.brandInk : t.ink2,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '$count',
              style: enjoyDisplayStyle(
                context,
                size: 24,
                color: selected ? t.brandInk : t.ink,
                height: 1.1,
              ),
            ),
          ],
        ),
      );

      final decorated = DecoratedBox(
        decoration: ShapeDecoration(
          color: selected ? t.brandSoft : Colors.transparent,
          shape: RoundedSuperellipseBorder(
            borderRadius: radius,
            side: BorderSide(
              color: selected
                  ? t.brandInk.withValues(alpha: 0.35)
                  : Colors.transparent,
            ),
          ),
        ),
        child: content,
      );

      if (onSelectStatus == null) return decorated;
      return EnjoyPressable(
        key: ValueKey('vocab-stat-${status.wire}'),
        onTap: () => onSelectStatus!(status),
        borderRadius: radius,
        semanticsLabel: '${vocabularyStatusLabel(l10n, status)}: $count',
        child: decorated,
      );
    }

    return EnjoyCard(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: useGrid ? 18 : 24,
          vertical: useGrid ? 18 : 22,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: EnjoyOverline(l10n.vocabularyQueueCount(stats.total)),
                ),
                const SizedBox(width: 8),
                Text(
                  l10n.vocabularyByStatus,
                  style: tt.bodySmall?.copyWith(fontSize: 12.5, color: t.ink3),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Semantics(
              label: barSummary,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: SizedBox(
                  height: 10,
                  child: nonZero.isEmpty
                      ? ColoredBox(color: t.sunk)
                      : Row(
                          children: [
                            for (final (i, (status, count))
                                in nonZero.indexed) ...[
                              if (i > 0) const SizedBox(width: 2),
                              Expanded(
                                flex: count,
                                child: ColoredBox(
                                  color: vocabularyStatusColor(t, status),
                                  child: const SizedBox.expand(),
                                ),
                              ),
                            ],
                          ],
                        ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (useGrid)
              Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: cell(parts[0].$1, parts[0].$2)),
                      const SizedBox(width: 12),
                      Expanded(child: cell(parts[1].$1, parts[1].$2)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: cell(parts[2].$1, parts[2].$2)),
                      const SizedBox(width: 12),
                      Expanded(child: cell(parts[3].$1, parts[3].$2)),
                    ],
                  ),
                ],
              )
            else
              Row(
                children: [
                  for (final (i, (status, count)) in parts.indexed) ...[
                    if (i > 0) const SizedBox(width: 12),
                    Expanded(child: cell(status, count)),
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }
}
