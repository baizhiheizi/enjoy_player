import 'package:enjoy_player/core/format/cached_date_format.dart';
import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class DictationList extends StatefulWidget {
  const DictationList({
    super.key,
    required this.attempts,
    required this.selectedAttempt,
    required this.onSelectAttempt,
  });

  final List<DictationRow> attempts;
  final DictationRow? selectedAttempt;
  final ValueChanged<DictationRow?> onSelectAttempt;

  @override
  State<DictationList> createState() => _DictationListState();
}

class _DictationListState extends State<DictationList> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    if (widget.attempts.isEmpty) return const SizedBox.shrink();

    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final count = widget.attempts.length;
    final outerRadius = BorderRadius.circular(t.radiusTile);

    return Container(
      margin: const EdgeInsets.only(top: 8),
      decoration: ShapeDecoration(
        color: t.sunk,
        shape: RoundedSuperellipseBorder(
          borderRadius: outerRadius,
          side: BorderSide(color: t.line),
        ),
      ),
      child: ClipRSuperellipse(
        borderRadius: outerRadius,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            EnjoyPressable(
              borderRadius: outerRadius,
              onTap: () => setState(() => _expanded = !_expanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n?.playerDictationPreviousAttempts(count) ??
                            'Previous dictations ($count)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.labelMedium?.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: t.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      _expanded ? EnjoyIcons.chevronUp : EnjoyIcons.chevronDown,
                      size: 18,
                      color: t.ink2,
                    ),
                  ],
                ),
              ),
            ),
            if (_expanded)
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: 12,
                  end: 12,
                  bottom: 12,
                ),
                child: Column(
                  children: [
                    for (final attempt in widget.attempts)
                      _buildAttemptTile(context, attempt, t, tt, l10n),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttemptTile(
    BuildContext context,
    DictationRow attempt,
    EnjoyThemeTokens t,
    TextTheme tt,
    AppLocalizations? l10n,
  ) {
    final isSelected = widget.selectedAttempt?.id == attempt.id;
    final accuracy = attempt.accuracy;
    final (accFg, accBg) = accuracy >= 80
        ? (t.scoreGood, t.scoreGoodContainer)
        : accuracy >= 60
        ? (t.scoreWarn, t.scoreWarnContainer)
        : (t.danger, t.scoreBadContainer);
    final localeTag =
        Localizations.maybeLocaleOf(context)?.toLanguageTag() ?? 'en';
    final timestamp = cachedDateFormat(
      'MMMd jm',
      localeTag,
    ).format(attempt.createdAt);
    final tileRadius = BorderRadius.circular(t.radiusControl);

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: EnjoyPressable(
        onTap: () => widget.onSelectAttempt(isSelected ? null : attempt),
        borderRadius: tileRadius,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: ShapeDecoration(
            color: isSelected ? t.youSoft : t.paper,
            shape: RoundedSuperellipseBorder(
              borderRadius: tileRadius,
              side: BorderSide(color: isSelected ? t.youLine : t.line),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: ShapeDecoration(
                        color: accBg,
                        shape: RoundedSuperellipseBorder(
                          borderRadius: BorderRadius.circular(t.radiusXs),
                        ),
                      ),
                      child: Text(
                        l10n?.playerDictationAttemptAccuracy(accuracy) ??
                            '$accuracy%',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.labelSmall?.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: accFg,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    timestamp,
                    style: tt.labelSmall?.copyWith(fontSize: 11, color: t.ink3),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                attempt.userInput,
                style: tt.bodySmall?.copyWith(fontSize: 13, color: t.ink),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 2,
                children: [
                  Text(
                    l10n?.playerDictationStatsCorrect(attempt.correctWords) ??
                        '${attempt.correctWords} correct',
                    style: tt.labelSmall?.copyWith(
                      fontSize: 11,
                      color: t.scoreGood,
                    ),
                  ),
                  Text(
                    l10n?.playerDictationStatsMissed(attempt.missedWords) ??
                        '${attempt.missedWords} missed',
                    style: tt.labelSmall?.copyWith(
                      fontSize: 11,
                      color: t.danger,
                    ),
                  ),
                  Text(
                    l10n?.playerDictationStatsExtra(attempt.extraWords) ??
                        '${attempt.extraWords} extra',
                    style: tt.labelSmall?.copyWith(
                      fontSize: 11,
                      color: t.scoreWarn,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
