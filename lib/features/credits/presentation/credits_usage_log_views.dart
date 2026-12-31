/// The sliver group for one page of usage logs (wide table vs narrow cards,
/// plus the pagination footer) and the reusable chips the two views share.
library;

import 'dart:math' as math;

import 'package:enjoy_player/core/format/cached_date_format.dart';
import 'package:enjoy_player/core/format/cached_number_format.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_icon_tile.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_pill_badge.dart';
import 'package:enjoy_player/features/credits/application/credits_usage_provider.dart';
import 'package:enjoy_player/features/credits/domain/credits_usage_filters.dart';
import 'package:enjoy_player/features/credits/domain/credits_usage_log.dart';
import 'package:enjoy_player/features/credits/domain/credits_usage_page.dart';
import 'package:enjoy_player/features/credits/presentation/credits_usage_filters.dart';
import 'package:enjoy_player/features/credits/presentation/credits_usage_format.dart';
import 'package:enjoy_player/features/credits/presentation/credits_usage_states.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

const double _kCellGutter = 16;
const double _kTableHorizontalInset = 18;

Widget creditsUsageLogsSliverGroup(
  BuildContext context, {
  required CreditsUsageFilters filters,
  required CreditsUsageFiltersCtrl ctrl,
  required CreditsUsagePage page,
}) {
  if (page.logs.isEmpty) {
    return SliverToBoxAdapter(
      child: CreditsUsageEmptyState(
        hasFilters: hasActiveCreditsUsageFilters(filters),
      ),
    );
  }

  final l10n = AppLocalizations.of(context)!;
  final t = EnjoyThemeTokens.of(context);
  final localeName = Localizations.localeOf(context).toString();

  return SliverMainAxisGroup(
    slivers: [
      const SliverToBoxAdapter(child: SizedBox(height: 14)),
      SliverLayoutBuilder(
        builder: (context, constraints) {
          if (constraints.crossAxisExtent >= t.breakpointMedium) {
            return SliverToBoxAdapter(
              child: EnjoyCard(
                padding: EdgeInsets.zero,
                clip: true,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minWidth: math.max(constraints.crossAxisExtent, 720),
                    ),
                    child: UsageTable(logs: page.logs, localeName: localeName),
                  ),
                ),
              ),
            );
          }
          return SliverPadding(
            padding: EdgeInsets.zero,
            sliver: SliverList.separated(
              itemCount: page.logs.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) =>
                  UsageLogCard(log: page.logs[index], localeName: localeName),
            ),
          );
        },
      ),
      const SliverToBoxAdapter(child: SizedBox(height: 12)),
      SliverLayoutBuilder(
        builder: (context, constraints) {
          final totalSuffix = !page.hasMore && page.logs.isNotEmpty
              ? ' · ${l10n.creditsUsageTotalRecords(filters.offset + page.logs.length)}'
              : '';
          final pageInfo =
              '${l10n.creditsUsagePageInfo((filters.offset ~/ filters.limit) + 1)}'
              '$totalSuffix';
          final pageInfoStyle = Theme.of(context).textTheme.bodySmall
              ?.copyWith(fontSize: 13, color: t.ink3);
          final prev = EnjoyButton.secondary(
            size: EnjoyButtonSize.small,
            onPressed: filters.offset == 0 ? null : ctrl.goToPreviousPage,
            child: Text(l10n.creditsUsagePrevious),
          );
          final next = EnjoyButton.secondary(
            size: EnjoyButtonSize.small,
            onPressed: !page.hasMore ? null : ctrl.goToNextPage,
            child: Text(l10n.creditsUsageNext),
          );
          if (constraints.crossAxisExtent < t.breakpointMedium) {
            return SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(pageInfo, style: pageInfoStyle),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: prev),
                      const SizedBox(width: 8),
                      Expanded(child: next),
                    ],
                  ),
                ],
              ),
            );
          }
          return SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
              child: Row(
                children: [
                  Expanded(child: Text(pageInfo, style: pageInfoStyle)),
                  prev,
                  const SizedBox(width: 8),
                  next,
                ],
              ),
            ),
          );
        },
      ),
    ],
  );
}

class UsageTable extends StatelessWidget {
  const UsageTable({required this.logs, required this.localeName, super.key});

  final List<CreditsUsageLog> logs;
  final String localeName;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final tf = cachedDateFormat('Hm', localeName);
    final number = cachedDecimalPattern(localeName);
    final cell = enjoyMonoStyle(context, size: 12.5, color: t.ink);
    final cellMuted = enjoyMonoStyle(context, size: 12.5, color: t.ink3);

    Widget headerCell(
      String label, {
      bool right = false,
      bool first = false,
      bool last = false,
    }) => Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        first ? _kTableHorizontalInset : (right ? _kCellGutter : 0),
        11,
        last ? _kTableHorizontalInset : 0,
        11,
      ),
      child: Align(
        alignment: right
            ? AlignmentDirectional.centerEnd
            : AlignmentDirectional.centerStart,
        child: EnjoyOverline(label),
      ),
    );

    Widget cellOf(
      Widget child, {
      bool right = false,
      bool first = false,
      bool last = false,
    }) => Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        first ? _kTableHorizontalInset : (right ? _kCellGutter : 0),
        11,
        last ? _kTableHorizontalInset : 0,
        11,
      ),
      child: Align(
        alignment: right
            ? AlignmentDirectional.centerEnd
            : AlignmentDirectional.centerStart,
        child: child,
      ),
    );

    return Table(
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      columnWidths: const {
        0: FixedColumnWidth(108 + _kTableHorizontalInset),
        1: FixedColumnWidth(68),
        2: FlexColumnWidth(1.6),
        3: FlexColumnWidth(1.0),
        4: FixedColumnWidth(104),
        5: FixedColumnWidth(116),
        6: IntrinsicColumnWidth(),
      },
      children: [
        TableRow(
          decoration: BoxDecoration(
            color: t.ground,
            border: Border(bottom: BorderSide(color: t.line)),
          ),
          children: [
            headerCell(l10n.creditsUsageTableDate, first: true),
            headerCell(l10n.creditsUsageTableTime),
            headerCell(l10n.creditsUsageTableService),
            headerCell(l10n.creditsUsageTableTier),
            headerCell(l10n.creditsUsageTableRequired, right: true),
            headerCell(l10n.creditsUsageTableUsedAfter, right: true),
            headerCell(l10n.creditsUsageTableStatus, right: true, last: true),
          ],
        ),
        for (final (i, log) in logs.indexed)
          TableRow(
            decoration: i < logs.length - 1
                ? BoxDecoration(
                    border: Border(bottom: BorderSide(color: t.line)),
                  )
                : null,
            children: [
              cellOf(Text(log.date, style: cell), first: true),
              cellOf(
                Text(
                  tf.format(
                    DateTime.fromMillisecondsSinceEpoch(
                      log.timestampMs,
                      isUtc: true,
                    ).toLocal(),
                  ),
                  style: cellMuted,
                ),
              ),
              cellOf(
                Text(
                  serviceTypeLabel(l10n, log.serviceType),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.labelLarge?.copyWith(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: t.ink,
                  ),
                ),
              ),
              cellOf(
                Text(
                  tierLabel(l10n, log.tier),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.bodySmall?.copyWith(fontSize: 13, color: t.ink2),
                ),
              ),
              cellOf(
                Text(
                  number.format(log.creditsRequired),
                  style: cell,
                  textAlign: TextAlign.end,
                ),
                right: true,
              ),
              cellOf(
                Text(number.format(log.usedAfter), style: cellMuted),
                right: true,
              ),
              cellOf(
                EnjoyPillBadge(
                  emphasized: !log.allowed,
                  label: log.allowed
                      ? l10n.creditsUsageAllowed
                      : l10n.creditsUsageDenied,
                ),
                right: true,
                last: true,
              ),
            ],
          ),
      ],
    );
  }
}

class UsageLogCard extends StatelessWidget {
  const UsageLogCard({required this.log, required this.localeName, super.key});

  final CreditsUsageLog log;
  final String localeName;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final number = cachedDecimalPattern(localeName);
    final when = DateTime.fromMillisecondsSinceEpoch(
      log.timestampMs,
      isUtc: true,
    ).toLocal();
    final whenText = cachedDateFormat('yMMMd jm', localeName).format(when);
    final statusLabel = log.allowed
        ? l10n.creditsUsageAllowed
        : l10n.creditsUsageDenied;
    final numberStyle = enjoyMonoStyle(
      context,
      size: 15,
      weight: FontWeight.w600,
      color: t.ink,
    );

    return EnjoyCard(
      padding: EdgeInsets.all(t.space16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              EnjoyIconTile(icon: serviceTypeIcon(log.serviceType)),
              SizedBox(width: t.space12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      whenText,
                      style: tt.titleSmall?.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: t.ink,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    SizedBox(height: t.space4),
                    Text(
                      'UTC · ${log.date}',
                      style: tt.bodySmall?.copyWith(
                        color: t.ink3,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: t.space8),
              EnjoyPillBadge(emphasized: !log.allowed, label: statusLabel),
            ],
          ),
          SizedBox(height: t.space12),
          Wrap(
            spacing: t.space8,
            runSpacing: t.space8,
            children: [
              _UsageMetaChip(label: serviceTypeLabel(l10n, log.serviceType)),
              _UsageMetaChip(label: tierLabel(l10n, log.tier)),
            ],
          ),
          SizedBox(height: t.space12),
          Row(
            children: [
              for (final (label, value) in [
                (
                  l10n.creditsUsageTableRequired,
                  number.format(log.creditsRequired),
                ),
                (
                  l10n.creditsUsageTableUsedBefore,
                  number.format(log.usedBefore),
                ),
                (l10n.creditsUsageTableUsedAfter, number.format(log.usedAfter)),
              ])
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: tt.labelSmall?.copyWith(color: t.ink3),
                      ),
                      SizedBox(height: t.space4),
                      Text(value, style: numberStyle),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _UsageMetaChip extends StatelessWidget {
  const _UsageMetaChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: ShapeDecoration(
        color: t.sunk,
        shape: StadiumBorder(side: BorderSide(color: t.line)),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: tt.labelSmall?.copyWith(
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
          color: t.ink2,
        ),
      ),
    );
  }
}
