/// Local-day grouping and localized day headers for the Craft feed.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/format/cached_date_format.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

int craftLocalDayKey(DateTime dt) {
  final local = dt.toLocal();
  return local.year * 10000 + local.month * 100 + local.day;
}

bool craftIsSameLocalDay(DateTime a, DateTime b) =>
    craftLocalDayKey(a) == craftLocalDayKey(b);

int countCraftEntriesOnLocalDay(
  List<CraftEntryModel> entries, {
  DateTime? reference,
}) {
  final targetKey = craftLocalDayKey(reference ?? DateTime.now());
  var count = 0;
  for (final entry in entries) {
    if (craftLocalDayKey(entry.createdAt) == targetKey) {
      count++;
    }
  }
  return count;
}

String craftDayHeaderForLocal(
  BuildContext context,
  DateTime localCreatedAt,
  AppLocalizations l10n, {
  int? todayDayKey,
  int? yesterdayDayKey,
  String? localeTag,
}) {
  final entryKey =
      localCreatedAt.year * 10000 +
      localCreatedAt.month * 100 +
      localCreatedAt.day;
  final todayKey = todayDayKey ?? craftLocalDayKey(DateTime.now());
  if (entryKey == todayKey) return l10n.craftTodayLabel;
  final yestKey =
      yesterdayDayKey ??
      craftLocalDayKey(DateTime.now().subtract(const Duration(days: 1)));
  if (entryKey == yestKey) return l10n.craftYesterdayLabel;
  final tag = localeTag ?? Localizations.localeOf(context).toLanguageTag();
  return cachedDateFormat('yMMMd', tag).format(localCreatedAt);
}

String craftDayHeaderFor(
  BuildContext context,
  DateTime createdAt,
  AppLocalizations l10n,
) {
  return craftDayHeaderForLocal(context, createdAt.toLocal(), l10n);
}
