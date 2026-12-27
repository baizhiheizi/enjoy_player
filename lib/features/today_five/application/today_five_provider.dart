/// Riverpod provider and lightweight telemetry logger for Today's 5 minutes.
library;

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/sample/application/starter_sample_launcher.dart';
import 'package:enjoy_player/features/sample/domain/starter_sample.dart';
import 'package:enjoy_player/features/today_five/domain/today_five_plan.dart';

final _todayFiveLog = logNamed('today5min');

void logTodayFiveEvent(
  String event, {
  int? itemCount,
  int? itemsCompleted,
  int? durationSeconds,
  TodayFivePracticeMode? mode,
  TodayFiveSourceKind? sourceKind,
  String? method,
  String? outcome,
  bool? usedHint,
  bool? recorded,
}) {
  final parts = <String>[
    event,
    if (itemCount != null) 'item_count=$itemCount',
    if (itemsCompleted != null) 'items_completed=$itemsCompleted',
    if (durationSeconds != null) 'duration_seconds=$durationSeconds',
    if (mode != null) 'mode=${mode.name}',
    if (sourceKind != null) 'source_kind=${sourceKind.wireName}',
    if (method != null) 'method=$method',
    if (outcome != null) 'outcome=$outcome',
    if (usedHint != null) 'used_hint=$usedHint',
    if (recorded != null) 'recorded=$recorded',
  ];
  _todayFiveLog.info(parts.join(' '));
}

Future<Directory> defaultTodayFiveCaptureDirectory() async {
  final tmp = await getTemporaryDirectory();
  final dir = Directory(p.join(tmp.path, 'today_five_captures'));
  if (!await dir.exists()) await dir.create(recursive: true);
  return dir;
}

final todayFiveCaptureDirProvider = Provider<Future<Directory> Function()>(
  (ref) => defaultTodayFiveCaptureDirectory,
);

final todayFivePlanProvider = FutureProvider.autoDispose<TodayFivePlan>((
  ref,
) async {
  final db = ref.watch(appDatabaseProvider);
  final prefs = ref.watch(appPreferencesCtrlProvider).valueOrNull;
  final localeTag = prefs?.nativeLanguage ?? 'en-US';
  final craftEntries = await db.craftEntryDao.listActiveEntries();
  final recordings = await db.recordingDao.listRecentScored();
  final vocabularyContexts = await db.vocabularyContextDao.listRecentContexts();
  StarterSampleManifest? sample;
  try {
    sample = await ref.watch(starterSampleManifestProvider.future);
  } on Object catch (e, st) {
    _todayFiveLog.fine('starter sample manifest load failed', e, st);
    sample = null;
  }
  return buildTodayFivePlan(
    now: DateTime.now(),
    craftEntries: craftEntries,
    recordings: recordings,
    vocabularyContexts: vocabularyContexts,
    sampleManifest: sample,
    localeTag: localeTag,
  );
});
