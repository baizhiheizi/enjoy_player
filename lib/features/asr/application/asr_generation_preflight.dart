/// Preflight DB and playable-source lookups for local-file cloud ASR.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/media_registry_provider.dart';
import 'package:enjoy_player/data/db/media_target_resolver.dart';
import 'package:enjoy_player/features/library/domain/media.dart';
import 'package:enjoy_player/core/media/playable_source.dart';

typedef AsrLocalSource = ({String uri, MediaKind kind, String language});

final class AsrGenerationPreflight {
  const AsrGenerationPreflight(this._ref);

  final Ref _ref;

  /// Resolves a local file playable source for [mediaId], or `null` when
  /// the media row is missing or not backed by a readable local file.
  Future<AsrLocalSource?> resolveLocalSource(String mediaId) async {
    final db = _ref.read(appDatabaseProvider);
    final media = await _ref.read(mediaRegistryProvider).getById(mediaId);
    final source = await resolvePlayableSource(db, mediaId);
    if (media == null || source is! LocalFilePlayableSource) {
      return null;
    }
    return (uri: source.uri, kind: media.kind, language: media.language);
  }

  /// Refreshes the duration in seconds for [mediaId], or `null` if deleted.
  Future<int?> lookupDurationSeconds(String mediaId) async {
    final refreshed = await _ref.read(mediaRegistryProvider).getById(mediaId);
    if (refreshed == null) return null;
    return refreshed.durationMs ~/ 1000;
  }
}

final asrGenerationPreflightProvider = Provider<AsrGenerationPreflight>(
  AsrGenerationPreflight.new,
);
