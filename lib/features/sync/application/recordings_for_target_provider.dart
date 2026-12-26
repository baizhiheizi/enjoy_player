/// Local recordings for a library media target (shadow-reading / transcript UI).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';

/// Lightweight timing projection for a media target's recordings.
final recordingTimingsForTargetProvider = StreamProvider.autoDispose
    .family<List<RecordingTiming>, ({String targetType, String targetId})>((
      ref,
      key,
    ) {
      return ref
          .watch(appDatabaseProvider)
          .recordingDao
          .watchTimingsByTarget(key.targetType, key.targetId);
    });
