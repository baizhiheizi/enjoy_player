/// Filter pill cluster shown above the credits usage results,
/// plus the date-picker plumbing that backs the start/end pills.
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_filter_pill.dart';
import 'package:enjoy_player/features/credits/application/credits_usage_provider.dart';
import 'package:enjoy_player/features/credits/domain/credits_usage_filters.dart';
import 'package:enjoy_player/features/credits/presentation/credits_usage_format.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

const List<String> kCreditsUsageServiceTypeValues = [
  'tts',
  'asr',
  'translation',
  'llm',
  'assessment',
];

bool hasActiveCreditsUsageFilters(CreditsUsageFilters f) {
  return (f.startDate != null && f.startDate!.isNotEmpty) ||
      (f.endDate != null && f.endDate!.isNotEmpty) ||
      (f.serviceType != null && f.serviceType!.isNotEmpty);
}

/// Formats a picked local calendar date as ASCII `YYYY-MM-DD` without shifting
/// through UTC (avoiding off-by-one-day shifts in positive UTC offsets).
String formatPickedCreditsUsageDate(DateTime picked) {
  final localDate = DateTime(picked.year, picked.month, picked.day);
  final year = localDate.year.toString().padLeft(4, '0');
  final month = localDate.month.toString().padLeft(2, '0');
  final day = localDate.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

class FiltersGroup extends StatelessWidget {
  const FiltersGroup({required this.filters, required this.ctrl, super.key});

  final CreditsUsageFilters filters;
  final CreditsUsageFiltersCtrl ctrl;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final hasFilters = hasActiveCreditsUsageFilters(filters);
    final service = filters.serviceType;
    final phone = MediaQuery.sizeOf(context).width < t.breakpointCompact;
    final pillHeight = phone ? t.iconButtonSizePhone : kEnjoyFilterPillHeight;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _CreditsDateFilterPill(
          label: l10n.creditsUsageStartDate,
          value: filters.startDate,
          height: pillHeight,
          clearTooltip: l10n.creditsUsageClearDateTooltip,
          onTap: () => pickCreditsUsageDate(
            context,
            initial: filters.startDate,
            onYmd: ctrl.setStartDate,
          ),
          onClear: () => ctrl.setStartDate(null),
        ),
        _CreditsDateFilterPill(
          label: l10n.creditsUsageEndDate,
          value: filters.endDate,
          height: pillHeight,
          clearTooltip: l10n.creditsUsageClearDateTooltip,
          onTap: () => pickCreditsUsageDate(
            context,
            initial: filters.endDate,
            onYmd: ctrl.setEndDate,
          ),
          onClear: () => ctrl.setEndDate(null),
        ),
        EnjoyFilterMenu<String?>(
          label: l10n.creditsUsageServiceType,
          value: service,
          active: service != null && service.isNotEmpty,
          height: pillHeight,
          entries: [
            (null, l10n.creditsServiceTypeAll),
            for (final v in kCreditsUsageServiceTypeValues)
              (v, serviceTypeLabel(l10n, v)),
          ],
          onChanged: ctrl.setServiceType,
        ),
        if (hasFilters)
          SizedBox(
            height: pillHeight,
            child: EnjoyButton.ghost(
              size: EnjoyButtonSize.small,
              onPressed: ctrl.clearFilters,
              child: Text(l10n.creditsUsageClearFilters),
            ),
          ),
        Text(
          l10n.creditsUsageUtcDates,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(fontSize: 12.5, color: t.ink3),
        ),
      ],
    );
  }
}

class _CreditsDateFilterPill extends StatelessWidget {
  const _CreditsDateFilterPill({
    required this.label,
    required this.value,
    required this.height,
    required this.clearTooltip,
    required this.onTap,
    required this.onClear,
  });

  final String label;
  final String? value;
  final double height;
  final String clearTooltip;
  final VoidCallback onTap;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final light = Theme.of(context).brightness == Brightness.light;
    final active = value != null && value!.isNotEmpty;
    final radius = BorderRadius.circular(kEnjoyFilterPillRadius);

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: active ? t.brandSoft : t.paper,
        shape: RoundedSuperellipseBorder(
          borderRadius: radius,
          side: BorderSide(
            color: active ? t.brandInk.withValues(alpha: 0.35) : t.line,
          ),
        ),
        shadows: light && !active ? t.shadowLift : const [],
      ),
      child: ClipRSuperellipse(
        borderRadius: radius,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: height),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: EnjoyPressable(
                  onTap: onTap,
                  borderRadius: radius,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: height),
                    child: Center(
                      widthFactor: 1,
                      child: Padding(
                        padding: EdgeInsetsDirectional.fromSTEB(
                          12,
                          6,
                          active ? 6 : 12,
                          6,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              EnjoyIcons.calendar,
                              size: 14,
                              color: active ? t.brandInk : t.ink3,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: tt.labelMedium?.copyWith(
                                  fontSize: kEnjoyFilterPillLabelSize,
                                  color: active ? t.brandInk : t.ink3,
                                ),
                              ),
                            ),
                            if (active) ...[
                              const SizedBox(width: 8),
                              Text(
                                value!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: enjoyMonoStyle(
                                  context,
                                  size: 13,
                                  color: t.brandInk,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (active)
                Tooltip(
                  message: clearTooltip,
                  child: EnjoyPressable(
                    onTap: onClear,
                    shape: const CircleBorder(),
                    semanticsLabel: clearTooltip,
                    child: SizedBox(
                      width: height >= 44 ? height : 30,
                      height: height,
                      child: Center(
                        child: Icon(
                          EnjoyIcons.close,
                          size: 14,
                          color: t.brandInk,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> pickCreditsUsageDate(
  BuildContext context, {
  required String? initial,
  required void Function(String?) onYmd,
}) async {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final parsed = initial != null ? DateTime.tryParse(initial) : null;
  final initialLocal = parsed != null
      ? DateTime(parsed.year, parsed.month, parsed.day)
      : today;
  final picked = await showDatePicker(
    context: context,
    initialDate: initialLocal,
    firstDate: DateTime(2020),
    lastDate: DateTime(now.year + 1, 12, 31),
  );
  if (picked == null || !context.mounted) return;
  onYmd(formatPickedCreditsUsageDate(picked));
}
