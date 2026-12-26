/// Idempotent starter sample import and first-line echo launch request.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/ids/enjoy_ids.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/media_registry.dart';
import 'package:enjoy_player/data/db/transcript_row.dart';
import 'package:enjoy_player/data/files/file_storage.dart';
import 'package:enjoy_player/data/subtitle/transcript_timeline_codec.dart';
import 'package:enjoy_player/features/player/domain/player_launch_request.dart';
import 'package:enjoy_player/features/sample/data/starter_sample_loader.dart';
import 'package:enjoy_player/features/sample/domain/starter_sample.dart';

const String kStarterSampleLaunchPath = '/?sample=1';

final _entryLog = logNamed('home.entry');

void logHomeEntrySelected(String entryPath, {WidgetRef? ref}) {
  _entryLog.info('entry_selected entry_path=$entryPath');
  ref
      ?.read(analyticsProvider)
      .capture(
        AnalyticsEvents.onboardingEntrySelected,
        properties: AnalyticsEvents.onboardingEntry(entryPath: entryPath),
      );
}

final starterSampleLoaderProvider = Provider<StarterSampleLoader>(
  (ref) => StarterSampleLoader(),
);

final starterSampleManifestProvider = FutureProvider<StarterSampleManifest>(
  (ref) => ref.watch(starterSampleLoaderProvider).loadManifest(),
);

final starterSampleLauncherProvider = Provider<StarterSampleLauncher>(
  (ref) => StarterSampleLauncher(
    db: ref.watch(appDatabaseProvider),
    loader: ref.watch(starterSampleLoaderProvider),
    storage: FileStorage(),
  ),
);

class StarterSampleLauncher {
  StarterSampleLauncher({
    required this._db,
    required this._loader,
    required this._storage,
  });

  final AppDatabase _db;
  final StarterSampleLoader _loader;
  final FileStorage _storage;

  String _contentHashFor(StarterSampleManifest manifest) =>
      sha256.convert(utf8.encode('starter-sample|${manifest.id}')).toString();

  Future<({String mediaId, StarterSampleManifest manifest})> ensureImported({
    required String userId,
    required String localeTag,
  }) async {
    final manifest = await _loader.loadManifest();
    final contentHash = _contentHashFor(manifest);
    final aid = enjoyLocalAudioAid(contentHashHex: contentHash, userId: userId);
    final mediaId = enjoyAudioId(aid: aid);
    final registry = MediaRegistry(_db);
    final existing = await registry.getAudioById(mediaId);
    if (existing == null) {
      final bytes = await _loader.loadAudioBytes(manifest);
      final ext = p.extension(manifest.audioAsset).replaceFirst('.', '');
      final imported = await _storage.importBytes(
        bytes,
        extension: ext.isEmpty ? 'mp3' : ext,
        title: manifest.titleForLocale(localeTag),
      );
      final now = DateTime.now();
      final language = canonicalMediaLanguageTag(manifest.language);
      final primaryLines = manifest.toPrimaryTranscriptLines();
      final translationLocale = manifest.translationLanguage;
      final secondaryLines = manifest.toSecondaryTranscriptLines(
        translationLocale,
      );

      await _db.transaction(() async {
        await registry.upsertAudio(
          AudioRow(
            id: mediaId,
            aid: aid,
            provider: 'user',
            title: manifest.titleForLocale(localeTag),
            description: manifest.descriptionForLocale(localeTag),
            thumbnailUrl: null,
            durationSeconds: (manifest.durationMs / 1000).round(),
            language: language,
            translationKey: language,
            sourceText: null,
            voice: null,
            source: 'starter-sample',
            localUri: imported.fileUri,
            md5: contentHash,
            size: imported.fileSize,
            localMtimeMs: imported.mtimeMs,
            mediaUrl: null,
            syncStatus: 'local',
            serverUpdatedAt: null,
            createdAt: now,
            updatedAt: now,
          ),
        );
        await _db.transcriptDao.upsert(
          buildTranscriptRow(
            id: enjoyTranscriptId(
              targetType: 'Audio',
              targetId: mediaId,
              language: language,
              source: 'ai',
            ),
            targetType: 'Audio',
            targetId: mediaId,
            language: language,
            source: 'ai',
            timelineJson: encodeTimelineJson(primaryLines),
            createdAt: now,
          ),
        );
        if (secondaryLines.isNotEmpty) {
          final secondaryLang = canonicalMediaLanguageTag(translationLocale);
          await _db.transcriptDao.upsert(
            buildTranscriptRow(
              id: enjoyTranscriptId(
                targetType: 'Audio',
                targetId: mediaId,
                language: secondaryLang,
                source: 'user',
              ),
              targetType: 'Audio',
              targetId: mediaId,
              language: secondaryLang,
              source: 'user',
              timelineJson: encodeTimelineJson(secondaryLines),
              createdAt: now,
            ),
          );
        }
      });
    }
    return (mediaId: mediaId, manifest: manifest);
  }

  PlayerLaunchRequest firstLineLaunchRequest({
    required String mediaId,
    required StarterSampleManifest manifest,
  }) {
    final first = manifest.lines.isEmpty ? null : manifest.lines.first;
    return PlayerLaunchRequest(
      mediaId: mediaId,
      startSec: first?.startSec ?? 0,
      endSec: first?.endSec,
      autoplay: true,
      activateClipWindow: first != null,
      restoreSession: false,
    );
  }
}
