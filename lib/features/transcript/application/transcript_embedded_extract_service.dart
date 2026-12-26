/// Application-layer orchestration for extracting embedded subtitle tracks.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart' as mk;

import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/media_target_resolver.dart';
import 'package:enjoy_player/features/player/application/player_engine.dart';
import 'package:enjoy_player/features/player/application/player_engine_capabilities.dart';
import 'package:enjoy_player/features/player/application/player_engine_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_repository_provider.dart';

final transcriptEmbeddedExtractServiceProvider =
    Provider<TranscriptEmbeddedExtractService>(
      (ref) => TranscriptEmbeddedExtractService(
        readDb: () => ref.read(appDatabaseProvider),
        readEngine: () => ref.read(playerEngineProvider),
        readTranscriptRepo: () => ref.read(transcriptRepositoryProvider),
      ),
    );

class TranscriptEmbeddedExtractService {
  TranscriptEmbeddedExtractService({
    required this._readDb,
    required this._readEngine,
    required this._readTranscriptRepo,
  });

  final AppDatabase Function() _readDb;
  final PlayerEngine? Function() _readEngine;
  final TranscriptRepository Function() _readTranscriptRepo;

  /// Returns `null` when [mediaId] has no playable URI, or the extracted count.
  Future<int?> extract(String mediaId) async {
    final uri = await resolvePlayableSourceUri(_readDb(), mediaId);
    if (uri == null) return null;

    final engine = _readEngine();
    final SubtitleTrackControl? subtitles = switch (engine) {
      SubtitleTrackControl control => control,
      _ => null,
    };
    final tracksStream = subtitles?.mkTracksStream;
    var playerSubs = <mk.SubtitleTrack>[];
    if (tracksStream != null) {
      final t = await tracksStream
          .firstWhere((e) => e.subtitle.isNotEmpty)
          .then<mk.Tracks?>((e) => e)
          .timeout(const Duration(seconds: 2), onTimeout: () => null);
      if (t != null) {
        playerSubs = t.subtitle;
      }
    }

    return _readTranscriptRepo().extractEmbeddedTracks(
      mediaId: mediaId,
      sourceUri: uri,
      playerSubtitleTracks: playerSubs,
    );
  }
}
