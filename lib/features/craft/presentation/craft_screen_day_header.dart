/// Local-day grouping and localized day headers for the Craft feed.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/format/cached_date_format.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

bool craftIsSameLocalDay(DateTime a, DateTime b) {
  final la = a.toLocal();
  final lb = b.toLocal();
  return la.year == lb.year && la.month == lb.month && la.day == lb.day;
}

String craftDayHeaderFor(
  BuildContext context,
  DateTime createdAt,
  AppLocalizations l10n,
) {
  final now = DateTime.now();
  if (craftIsSameLocalDay(createdAt, now)) return l10n.craftTodayLabel;
  final yesterday = now.subtract(const Duration(days: 1));
  if (craftIsSameLocalDay(createdAt, yesterday)) {
    return l10n.craftYesterdayLabel;
  }
  final fmt = cachedDateFormat(
    'yMMMd',
    Localizations.localeOf(context).toLanguageTag(),
  );
  return fmt.format(createdAt.toLocal());
}
