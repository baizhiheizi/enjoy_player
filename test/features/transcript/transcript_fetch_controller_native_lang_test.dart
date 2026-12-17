import 'package:drift/native.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/transcript/application/transcript_fetch_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_repository_provider.dart';
import 'package:enjoy_player/features/transcript/domain/transcript_fetch_status.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Prefs notifier that always reports learning `en-US` / native `zh-CN`.
class _NativePrefsCtrl extends AppPreferencesCtrl {
  @override
  Future<AppPreferencesState> build() async => const AppPreferencesState(
    locale: kAppDefaultDisplayLocale,
    learningLanguage: 'en-US',
    nativeLanguage: 'zh-CN',
  );
}

/// Records every `resolveOnOpen` invocation so the controller test can assert
/// the native language is forwarded on both open and refresh.
class _RecordingRepo extends TranscriptRepository {
  _RecordingRepo(super.db, {this.skippable = false, this.detectedLanguage});

  final bool skippable;
  final String? detectedLanguage;
  int skippableChecks = 0;

  final List<
    ({
      bool forceCloud,
      bool fetchCloud,
      String? nativeLanguage,
      String? learningLanguage,
    })
  >
  calls = [];

  @override
  Future<bool> isCloudFetchSkippable(String mediaId) async {
    skippableChecks++;
    return skippable;
  }

  @override
  Future<TranscriptResolveResult> resolveOnOpen(
    String mediaId, {
    bool forceCloud = false,
    bool fetchCloud = true,
    bool bypassCache = false,
    bool preferVideoLanguagePrimary = false,
    String? nativeLanguage,
    String? learningLanguage,
  }) async {
    calls.add((
      forceCloud: forceCloud,
      fetchCloud: fetchCloud,
      nativeLanguage: nativeLanguage,
      learningLanguage: learningLanguage,
    ));
    return TranscriptResolveResult(
      hasTracks: false,
      detectedLanguage: detectedLanguage,
    );
  }
}

void main() {
  group('TranscriptFetchCtrl native language', () {
    late AppDatabase db;
    late ProviderContainer container;
    late _RecordingRepo repo;

    setUp(() {
      db = AppDatabase(executor: NativeDatabase.memory());
      repo = _RecordingRepo(db);
      container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          transcriptRepositoryProvider.overrideWithValue(repo),
          appPreferencesCtrlProvider.overrideWith(_NativePrefsCtrl.new),
        ],
      );
    });

    tearDown(() async {
      for (var i = 0; i < 8; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      container.dispose();
      await db.close();
    });

    test(
      'T009: resolveOnOpen forwards native language when signed in',
      () async {
        await container.read(appPreferencesCtrlProvider.future);

        const mediaId = 'media-native-open';
        final ctrl = container.read(
          transcriptFetchCtrlProvider(mediaId).notifier,
        );
        await ctrl.resolveOnOpen(signedIn: true);

        expect(repo.calls, hasLength(1));
        expect(repo.calls.single.fetchCloud, isTrue);
        expect(repo.calls.single.forceCloud, isFalse);
        expect(repo.calls.single.nativeLanguage, 'zh-CN');
        expect(repo.calls.single.learningLanguage, 'en-US');
      },
    );

    test('T009: unsigned open forwards no native language', () async {
      await container.read(appPreferencesCtrlProvider.future);

      const mediaId = 'media-native-unsigned';
      final ctrl = container.read(
        transcriptFetchCtrlProvider(mediaId).notifier,
      );
      await ctrl.resolveOnOpen(signedIn: false);

      expect(repo.calls, hasLength(1));
      expect(repo.calls.single.fetchCloud, isFalse);
      expect(repo.calls.single.nativeLanguage, isNull);
    });

    test('T014: refreshFromCloud forwards native language (FR-010)', () async {
      await container.read(appPreferencesCtrlProvider.future);

      const mediaId = 'media-native-refresh';
      final ctrl = container.read(
        transcriptFetchCtrlProvider(mediaId).notifier,
      );
      await ctrl.refreshFromCloud(signedIn: true);

      expect(repo.calls, hasLength(1));
      expect(repo.calls.single.fetchCloud, isTrue);
      expect(repo.calls.single.forceCloud, isTrue);
      expect(repo.calls.single.nativeLanguage, 'zh-CN');
      expect(repo.calls.single.learningLanguage, 'en-US');
    });

    test(
      'resolveOnOpen checks isCloudFetchSkippable once and skips cloud fetch when skippable',
      () async {
        final skipRepo = _RecordingRepo(db, skippable: true);
        final skipContainer = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            transcriptRepositoryProvider.overrideWithValue(skipRepo),
            appPreferencesCtrlProvider.overrideWith(_NativePrefsCtrl.new),
          ],
        );
        addTearDown(skipContainer.dispose);
        await skipContainer.read(appPreferencesCtrlProvider.future);

        const mediaId = 'media-skippable';
        final ctrl = skipContainer.read(
          transcriptFetchCtrlProvider(mediaId).notifier,
        );
        await ctrl.resolveOnOpen(signedIn: true);

        expect(skipRepo.skippableChecks, 1);
        expect(skipRepo.calls.single.fetchCloud, isFalse);
      },
    );

    test(
      'patches playerControllerProvider session language when detectedLanguage arrives for unknown session',
      () async {
        final detectedRepo = _RecordingRepo(db, detectedLanguage: 'es-ES');
        final patchContainer = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            transcriptRepositoryProvider.overrideWithValue(detectedRepo),
            appPreferencesCtrlProvider.overrideWith(_NativePrefsCtrl.new),
          ],
        );
        addTearDown(patchContainer.dispose);
        await patchContainer.read(appPreferencesCtrlProvider.future);

        const mediaId = 'media-detected-lang';
        final now = DateTime.utc(2026);
        patchContainer
            .read(playerControllerProvider.notifier)
            .publishSession(
              PlaybackSession(
                mediaId: mediaId,
                dexieTargetType: 'Video',
                mediaType: 'video',
                mediaTitle: 'Test',
                durationSeconds: 60,
                currentTimeSeconds: 0,
                currentSegmentIndex: 0,
                language: 'und',
                startedAt: now,
                lastActiveAt: now,
              ),
            );

        final ctrl = patchContainer.read(
          transcriptFetchCtrlProvider(mediaId).notifier,
        );
        await ctrl.resolveOnOpen(signedIn: true);

        expect(
          patchContainer.read(playerControllerProvider)?.language,
          'es-ES',
        );
      },
    );
  });
}
