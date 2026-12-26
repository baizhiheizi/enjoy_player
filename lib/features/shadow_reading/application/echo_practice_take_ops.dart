/// Preview playback, take deletion, cache invalidation, and analytics helpers
/// for `EchoPracticeSession`.
library;

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/audio/recording_preview_player_provider.dart';
import 'package:enjoy_player/core/echo/echo_region_key.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/shadow_reading/application/echo_practice_session_state.dart';
import 'package:enjoy_player/features/shadow_reading/application/shadow_take_providers.dart';
import 'package:enjoy_player/features/shadow_reading/application/shadow_take_store.dart';

void invalidateEchoRegionRecordings(Ref ref, EchoRegionKey region) {
  ref.invalidate(
    echoRegionRecordingsOnceProvider(EchoRegionRecordingsQuery.of(region)),
  );
}

Future<RecordingRow?> fetchSelectedEchoTake(
  Ref ref, {
  required EchoRegionKey region,
  required String? Function() readSelectedTakeId,
}) async {
  final query = EchoRegionRecordingsQuery.of(region);
  final list = await ref.refresh(
    echoRegionRecordingsOnceProvider(query).future,
  );
  if (!ref.mounted) return null;
  return resolveSelectedTake(list, readSelectedTakeId());
}

EchoPracticeNotice echoTakeStopErrorNotice(Object error) {
  if (error is TakeFileMissingException) {
    return const EchoPracticeNotice(kind: EchoPracticeNoticeKind.fileNotFound);
  }
  return EchoPracticeNotice(
    kind: EchoPracticeNoticeKind.saveFailed,
    detail: shortEchoSaveError(error),
  );
}

Future<bool> playOrPauseEchoTake(
  Ref ref,
  String path, {
  required Logger log,
}) async {
  try {
    await ref.read(recordingPreviewPlayerProvider).playOrPauseTake(path);
    return true;
  } catch (e, st) {
    log.warning('shadow take playback failed', e, st);
    return false;
  }
}

Future<void> deleteEchoTake(
  Ref ref, {
  required ShadowTakeStore takeStore,
  required RecordingRow row,
  required Logger log,
}) async {
  final preview = ref.read(recordingPreviewPlayerProvider);
  final lp = row.localPath;
  if (lp != null && lp.isNotEmpty) {
    try {
      if (preview.loadedPath == File(lp).absolute.path) {
        await preview.stop();
      }
    } on Object catch (e, st) {
      log.warning('preview stop before delete failed', e, st);
    }
  }
  await takeStore.deleteTake(row);
}

void captureEchoPracticeStarted(Ref ref, {required String surface}) {
  ref
      .read(analyticsProvider)
      .capture(
        AnalyticsEvents.practiceSessionStarted,
        properties: AnalyticsEvents.practiceStarted(
          surface: surface,
          itemCount: 1,
        ),
      );
}

void captureEchoPracticeCompleted(
  Ref ref, {
  required String surface,
  required int durationMs,
}) {
  ref
      .read(analyticsProvider)
      .capture(
        AnalyticsEvents.practiceSessionCompleted,
        properties: AnalyticsEvents.practiceCompleted(
          surface: surface,
          durationSeconds: (durationMs / 1000).round(),
          itemsCompleted: 1,
        ),
      );
}
