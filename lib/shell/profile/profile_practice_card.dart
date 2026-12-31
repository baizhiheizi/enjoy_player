/// Profile Practice statistics card.
library;

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/features/library/domain/learning_statistics.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

const double _kFigureSize = 32;

/// Structured duration segments separating numbers from localized units.
List<({String text, bool isUnit})> profileDurationSegments(
  AppLocalizations l10n,
  int ms,
) {
  final minutes = ms ~/ 60000;
  if (minutes < 60) {
    return [
      (text: '$minutes', isUnit: false),
      (text: ' ${l10n.profileMinutesUnit}', isUnit: true),
    ];
  }
  final h = minutes ~/ 60;
  final m = (minutes % 60).toString().padLeft(2, '0');
  return [
    (text: '$h', isUnit: false),
    (text: l10n.profileHoursUnit, isUnit: true),
    (text: ' $m', isUnit: false),
    (text: l10n.profileShortMinutesUnit, isUnit: true),
  ];
}

class ProfilePracticeCard extends StatelessWidget {
  const ProfilePracticeCard({super.key, required this.stats});

  final LearningStatistics? stats;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final compact = MediaQuery.sizeOf(context).width < t.breakpointCompact;
    final s = stats;
    final totalMs =
        (s?.today.recordingDurationMs ?? 0) +
        (s?.week.recordingDurationMs ?? 0) +
        (s?.month.recordingDurationMs ?? 0);
    final cells = [
      (l10n.profileStatTodayTitle, s?.today.recordingDurationMs),
      (l10n.profileStatWeekTitle, s?.week.recordingDurationMs),
      (l10n.profileStatMonthTitle, s?.month.recordingDurationMs),
    ];
    return EnjoyCard(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 18 : 24,
          vertical: compact ? 18 : 22,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(child: EnjoyOverline(l10n.profileSectionPractice)),
                Flexible(
                  child: Text(
                    l10n.profileSyncedFromAccount,
                    maxLines: 1,
                    textAlign: TextAlign.end,
                    overflow: TextOverflow.ellipsis,
                    style: tt.bodySmall?.copyWith(
                      fontSize: 12.5,
                      color: t.ink3,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, (label, ms)) in cells.indexed) ...[
                  if (i > 0) const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _ProfileFigure(
                          segments: ms == null
                              ? const [(text: '—', isUnit: false)]
                              : profileDurationSegments(l10n, ms),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          label,
                          style: tt.bodySmall?.copyWith(
                            fontSize: 12.5,
                            color: t.ink3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
            if (totalMs == 0) ...[
              const SizedBox(height: 14),
              Text(
                l10n.profilePracticeEmptyHint,
                style: tt.bodySmall?.copyWith(fontSize: 12.5, color: t.ink3),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProfileFigure extends StatelessWidget {
  const _ProfileFigure({required this.segments});

  final List<({String text, bool isUnit})> segments;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final unitStyle = tt.bodyMedium?.copyWith(
      fontSize: 15,
      fontWeight: FontWeight.w400,
      color: t.ink3,
      height: 1,
    );
    final figure = Text.rich(
      TextSpan(
        children: [
          for (final seg in segments)
            TextSpan(text: seg.text, style: seg.isUnit ? unitStyle : null),
        ],
      ),
      maxLines: 1,
      softWrap: false,
      style: enjoyDisplayStyle(
        context,
        size: _kFigureSize,
        color: t.ink,
        height: 1,
      ),
    );
    return SizedBox(
      height: _kFigureSize,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.bottomStart,
        child: figure,
      ),
    );
  }
}
