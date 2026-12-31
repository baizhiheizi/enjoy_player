library;

import 'package:enjoy_player/core/network/proxy/proxy_providers.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/data/api/services/api_providers.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/library/application/library_repository_provider.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/transcript/data/client_profile.dart';
import 'package:enjoy_player/features/transcript/data/transcript_repository.dart';
import 'package:enjoy_player/features/transcript/data/youtube_caption_fetcher.dart';
import 'package:enjoy_player/features/transcript/data/youtube_profiles_provider.dart';
import 'package:http/http.dart' as http;
import 'package:riverpod_annotation/riverpod_annotation.dart';

export '../data/transcript_repository.dart';

part 'transcript_repository_provider.g.dart';

@Riverpod(keepAlive: true)
TranscriptRepository transcriptRepository(Ref ref) {
  final db = ref.watch(appDatabaseProvider);
  final api = ref.watch(transcriptApiProvider);
  final yt = ref.watch(youtubeTranscriptsClientProvider);
  final profilesAsync = ref.watch(youtubeProfilesProvider);
  final profiles = profilesAsync.maybeWhen(
    data: (p) => p,
    orElse: () => resolveCaptionClientProfiles(const []),
  );
  final httpClient = http.Client();
  ref.onDispose(httpClient.close);
  final fetcher = YoutubeCaptionFetcher(
    httpClient: httpClient,
    profiles: profiles,
    transportFailureHint: ref
        .watch(systemProxyCoordinatorProvider)
        .transportFailureHint,
  );
  final libraryRepo = ref.watch(mediaLibraryRepositoryProvider);
  final repo = TranscriptRepository(
    db,
    transcriptApi: api,
    youtubeTranscripts: yt,
    youtubeFetcher: fetcher,
    enqueueJob: ref.watch(syncEnqueueJobProvider),
    backfillVideoLanguage: libraryRepo.patchVideoLanguageIfUnknown,
  );
  ref.onDispose(repo.dispose);
  return repo;
}
