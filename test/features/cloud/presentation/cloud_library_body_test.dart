import 'dart:async';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/theme/widgets/error_state.dart';
import 'package:enjoy_player/core/theme/widgets/media_card.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/audio_api.dart';
import 'package:enjoy_player/data/api/services/video_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/auth_required_callout.dart';
import 'package:enjoy_player/features/cloud/application/cloud_add_to_library.dart';
import 'package:enjoy_player/features/cloud/application/cloud_providers.dart';
import 'package:enjoy_player/features/cloud/data/cloud_index_repository.dart';
import 'package:enjoy_player/features/cloud/domain/cloud_pagination.dart';
import 'package:enjoy_player/features/cloud/domain/cloud_sort_order.dart';
import 'package:enjoy_player/features/cloud/domain/remote_library_item.dart';
import 'package:enjoy_player/features/cloud/presentation/cloud_library_body.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

class _SignedInAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(
    profile: UserProfile(id: 'test-user', email: 't@example.com', name: 'Test'),
  );
}

class _SignedOutAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedOut();
}

class _NullPlayerController extends PlayerController {
  @override
  PlaybackSession? build() => null;
}

/// Membership check that never resolves until [completer] completes.
class _PendingCloudAddToLibrary extends CloudAddToLibrary {
  _PendingCloudAddToLibrary(super.db, this.completer);

  final Completer<bool> completer;

  @override
  Stream<Set<String>> watchLibraryIds({required bool isVideo}) =>
      Stream.fromFuture(
        completer.future.then(
          (inLib) => inLib ? const {'a1'} : const <String>{},
        ),
      );
}

PlaybackSession _session(String mediaId) {
  return PlaybackSession(
    mediaId: mediaId,
    dexieTargetType: 'Audio',
    mediaType: 'audio',
    mediaTitle: 'Podcast Episode 1',
    durationSeconds: 300,
    currentTimeSeconds: 0,
    currentSegmentIndex: 0,
    language: 'en',
    startedAt: DateTime(2024, 1, 1),
    lastActiveAt: DateTime(2024, 1, 1),
  );
}

/// A fake [CloudIndexRepository] that returns canned items.
class _FakeCloudIndexRepository extends CloudIndexRepository {
  _FakeCloudIndexRepository({
    this.fakeAudios = const [],
    this.fakeVideos = const [],
  }) : super(
         audioApi: AudioApi(_dummyClient()),
         videoApi: VideoApi(_dummyClient()),
       );

  final List<RemoteLibraryItem> fakeAudios;
  final List<RemoteLibraryItem> fakeVideos;

  @override
  Future<List<RemoteLibraryItem>> fetchAudios({
    int page = 1,
    CloudSortOrder sortOrder = CloudSortOrder.defaultOrder,
  }) async => fakeAudios;

  @override
  Future<List<RemoteLibraryItem>> fetchVideos({
    int page = 1,
    CloudSortOrder sortOrder = CloudSortOrder.defaultOrder,
  }) async => fakeVideos;
}

ApiClient _dummyClient() {
  return ApiClient(
    httpClient: MockClient((_) async => http.Response('', 404)),
    getBaseUrl: () async => 'http://localhost',
    getAccessToken: () async => null,
  );
}

RemoteLibraryItem _audioItem({
  String id = 'audio-1',
  String title = 'Podcast Episode 1',
  String language = 'en',
  int durationSeconds = 300,
  DateTime? updatedAt,
}) {
  final stamp = updatedAt ?? DateTime.utc(2024, 1, 1);
  return RemoteLibraryItem(
    id: id,
    isVideo: false,
    title: title,
    durationSeconds: durationSeconds,
    language: language,
    provider: 'user',
    updatedAt: stamp,
    createdAt: stamp,
    rawJson: {'id': id, 'updatedAt': stamp.toIso8601String()},
  );
}

RemoteLibraryItem _videoItem({
  String id = 'video-1',
  String title = 'Lecture 1',
  DateTime? updatedAt,
}) {
  final stamp = updatedAt ?? DateTime.utc(2024, 1, 1);
  return RemoteLibraryItem(
    id: id,
    isVideo: true,
    title: title,
    durationSeconds: 600,
    language: 'en',
    provider: 'user',
    updatedAt: stamp,
    createdAt: stamp,
    rawJson: {'id': id, 'updatedAt': stamp.toIso8601String()},
  );
}

Widget _wrap({required Widget child, required List<Override> overrides}) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );
}

/// Builds a [CloudLibraryBody] inside a [DefaultTabController] harness.
Widget _harness({
  required List<Override> overrides,
  int initialTabIndex = 0,
  GlobalKey<CloudLibraryBodyState>? stateKey,
}) {
  return _wrap(
    overrides: overrides,
    child: DefaultTabController(
      length: 2,
      initialIndex: initialTabIndex,
      child: Builder(
        builder: (context) {
          final tabController = DefaultTabController.of(context);
          return CloudLibraryBody(key: stateKey, tabController: tabController);
        },
      ),
    ),
  );
}

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  List<Override> signedInOverrides({
    List<RemoteLibraryItem> audios = const [],
    List<RemoteLibraryItem> videos = const [],
    CloudAddToLibrary? addToLibrary,
  }) {
    return [
      appDatabaseProvider.overrideWithValue(db),
      authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
      playerControllerProvider.overrideWith(_NullPlayerController.new),
      activePlaybackMediaIdProvider.overrideWith(
        (ref) => ref.watch(playerControllerProvider.select((s) => s?.mediaId)),
      ),
      cloudIndexRepositoryProvider.overrideWithValue(
        _FakeCloudIndexRepository(fakeAudios: audios, fakeVideos: videos),
      ),
      cloudAddToLibraryProvider.overrideWithValue(
        addToLibrary ?? CloudAddToLibrary(db),
      ),
    ];
  }

  group('CloudLibraryBody', () {
    testWidgets('shows auth required callout when signed out', (tester) async {
      await tester.pumpWidget(
        _harness(
          overrides: [
            authCtrlProvider.overrideWith(_SignedOutAuthCtrl.new),
            playerControllerProvider.overrideWith(_NullPlayerController.new),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AuthRequiredCallout), findsOneWidget);
    });

    testWidgets('shows video grid with items when signed in', (tester) async {
      final stateKey = GlobalKey<CloudLibraryBodyState>();
      await tester.pumpWidget(
        _harness(
          stateKey: stateKey,
          overrides: signedInOverrides(
            videos: [
              _videoItem(id: 'v1', title: 'Lecture 1'),
              _videoItem(id: 'v2', title: 'Lecture 2'),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      stateKey.currentState!.refreshActiveTab();
      await tester.pumpAndSettle();

      expect(find.text('Lecture 1'), findsOneWidget);
      expect(find.text('Lecture 2'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets('shows audio list on second tab', (tester) async {
      final stateKey = GlobalKey<CloudLibraryBodyState>();
      await tester.pumpWidget(
        _harness(
          stateKey: stateKey,
          initialTabIndex: 1,
          overrides: signedInOverrides(
            audios: [
              _audioItem(id: 'a1', title: 'Podcast Episode 1'),
              _audioItem(id: 'a2', title: 'Podcast Episode 2'),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      stateKey.currentState!.refreshActiveTab();
      await tester.pumpAndSettle();

      expect(find.text('Podcast Episode 1'), findsOneWidget);
      expect(find.text('Podcast Episode 2'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets(
      'hides unknown language badge and zero duration on audio rows',
      (tester) async {
        final stateKey = GlobalKey<CloudLibraryBodyState>();
        await tester.pumpWidget(
          _harness(
            stateKey: stateKey,
            initialTabIndex: 1,
            overrides: signedInOverrides(
              audios: [
                _audioItem(
                  id: 'a1',
                  title: 'Her curiosity',
                  language: 'und',
                  durationSeconds: 0,
                ),
                _audioItem(id: 'a2', title: 'American life', language: 'en'),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        stateKey.currentState!.refreshActiveTab();
        await tester.pumpAndSettle();

        expect(find.text('Her curiosity'), findsOneWidget);
        expect(find.text('UND'), findsNothing);
        expect(find.text('0:00'), findsNothing);
        expect(find.text('EN'), findsOneWidget);
        expect(find.text('5:00'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
      },
    );

    testWidgets('shows empty state for videos when no items', (tester) async {
      final stateKey = GlobalKey<CloudLibraryBodyState>();
      await tester.pumpWidget(
        _harness(
          stateKey: stateKey,
          overrides: signedInOverrides(videos: []),
        ),
      );
      await tester.pumpAndSettle();

      stateKey.currentState!.refreshActiveTab();
      await tester.pumpAndSettle();

      expect(find.text('No cloud video yet'), findsOneWidget);
    });

    testWidgets('shows empty state for audios when no items', (tester) async {
      final stateKey = GlobalKey<CloudLibraryBodyState>();
      await tester.pumpWidget(
        _harness(
          stateKey: stateKey,
          initialTabIndex: 1,
          overrides: signedInOverrides(audios: []),
        ),
      );
      await tester.pumpAndSettle();

      stateKey.currentState!.refreshActiveTab();
      await tester.pumpAndSettle();

      expect(find.text('No cloud audio yet'), findsOneWidget);
    });

    testWidgets('pending membership rows skip player rebuilds until resolved', (
      tester,
    ) async {
      final membership = Completer<bool>();
      final stateKey = GlobalKey<CloudLibraryBodyState>();
      await tester.pumpWidget(
        _harness(
          stateKey: stateKey,
          initialTabIndex: 1,
          overrides: signedInOverrides(
            audios: [_audioItem(id: 'a1')],
            addToLibrary: _PendingCloudAddToLibrary(db, membership),
          ),
        ),
      );
      await tester.pumpAndSettle();

      stateKey.currentState!.refreshActiveTab();
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(CloudLibraryBody)),
        listen: false,
      );
      MediaCardRow currentRow() =>
          tester.widget<MediaCardRow>(find.byType(MediaCardRow));

      final before = currentRow();
      expect(before.heroArtworkMediaId, isNull);

      container
          .read(playerControllerProvider.notifier)
          .publishSession(_session('a1'));
      await tester.pump();
      expect(
        identical(currentRow(), before),
        isTrue,
        reason:
            'a not-yet-in-library row does not subscribe to playback changes',
      );

      membership.complete(true);
      await tester.pumpAndSettle();
      expect(currentRow().heroArtworkMediaId, isNull);

      container
          .read(playerControllerProvider.notifier)
          .publishSession(_session('a2'));
      await tester.pumpAndSettle();
      expect(currentRow().heroArtworkMediaId, 'a1');
    });

    testWidgets('addToLibrary logs and surfaces AppNotice error on failure', (
      tester,
    ) async {
      final stateKey = GlobalKey<CloudLibraryBodyState>();
      await tester.pumpWidget(
        _harness(
          stateKey: stateKey,
          initialTabIndex: 1,
          overrides: signedInOverrides(
            audios: [_audioItem(id: 'a-fail', title: 'Broken Audio')],
            addToLibrary: _ThrowingCloudAddToLibrary(db),
          ),
        ),
      );
      await tester.pumpAndSettle();

      stateKey.currentState!.refreshActiveTab();
      await tester.pumpAndSettle();

      await tester.tap(find.byType(IconButton).first);
      await tester.pumpAndSettle();

      final l10n = AppLocalizations.of(
        tester.element(find.byType(CloudLibraryBody)),
      )!;
      expect(find.text(l10n.errorGenericLoadFailed), findsOneWidget);
      expect(find.textContaining('add failed'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets('refreshActiveTab reset overrides in-flight initial load', (
      tester,
    ) async {
      final firstGate = Completer<List<RemoteLibraryItem>>();
      final repo = _GatedCloudIndexRepository(firstGate);
      final stateKey = GlobalKey<CloudLibraryBodyState>();
      await tester.pumpWidget(
        _harness(
          stateKey: stateKey,
          initialTabIndex: 0,
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
            playerControllerProvider.overrideWith(_NullPlayerController.new),
            cloudIndexRepositoryProvider.overrideWithValue(repo),
            cloudAddToLibraryProvider.overrideWithValue(CloudAddToLibrary(db)),
          ],
        ),
      );
      await tester.pumpAndSettle();

      stateKey.currentState!.refreshActiveTab();
      await tester.pump();
      expect(repo.videoCalls, 1);

      stateKey.currentState!.refreshActiveTab();
      await tester.pumpAndSettle();
      expect(repo.videoCalls, 2);
      expect(find.text('Fresh Video'), findsOneWidget);

      firstGate.complete([_videoItem(id: 'stale', title: 'Stale Video')]);
      await tester.pumpAndSettle();
      expect(find.text('Stale Video'), findsNothing);
      expect(find.text('Fresh Video'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets('initial fetch failure shows ErrorState with retry', (
      tester,
    ) async {
      final stateKey = GlobalKey<CloudLibraryBodyState>();
      await tester.pumpWidget(
        _harness(
          stateKey: stateKey,
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
            playerControllerProvider.overrideWith(_NullPlayerController.new),
            cloudIndexRepositoryProvider.overrideWithValue(
              _ThrowingCloudIndexRepository(),
            ),
            cloudAddToLibraryProvider.overrideWithValue(CloudAddToLibrary(db)),
          ],
        ),
      );
      await tester.pumpAndSettle();

      stateKey.currentState!.refreshActiveTab();
      await tester.pumpAndSettle();

      expect(find.byType(ErrorState), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets(
      'initial load uses newestFirst and sorts single-page ascending fallback',
      (tester) async {
        final repo = _RecordingCloudIndexRepository(
          audios: [
            _audioItem(
              id: 'a-old',
              title: 'Older Audio',
              updatedAt: DateTime.utc(2026, 1, 1),
            ),
            _audioItem(
              id: 'a-new',
              title: 'Newer Audio',
              updatedAt: DateTime.utc(2026, 1, 5),
            ),
          ],
          videos: [
            _videoItem(
              id: 'v-old',
              title: 'Older Video',
              updatedAt: DateTime.utc(2026, 1, 1),
            ),
            _videoItem(
              id: 'v-new',
              title: 'Newer Video',
              updatedAt: DateTime.utc(2026, 1, 5),
            ),
          ],
        );
        final stateKey = GlobalKey<CloudLibraryBodyState>();
        await tester.pumpWidget(
          _harness(
            stateKey: stateKey,
            initialTabIndex: 1,
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
              playerControllerProvider.overrideWith(_NullPlayerController.new),
              cloudIndexRepositoryProvider.overrideWithValue(repo),
              cloudAddToLibraryProvider.overrideWithValue(
                CloudAddToLibrary(db),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        stateKey.currentState!.refreshActiveTab();
        await tester.pumpAndSettle();

        expect(repo.audioCalls.first, (
          page: 1,
          sortOrder: CloudSortOrder.newestFirst,
        ));

        final newerY = tester.getTopLeft(find.text('Newer Audio')).dy;
        final olderY = tester.getTopLeft(find.text('Older Audio')).dy;
        expect(newerY, lessThan(olderY));

        final tabController = DefaultTabController.of(
          tester.element(find.byType(CloudLibraryBody)),
        );
        tabController.index = 0;
        await tester.pumpAndSettle();
        stateKey.currentState!.refreshActiveTab();
        await tester.pumpAndSettle();

        expect(repo.videoCalls.first, (
          page: 1,
          sortOrder: CloudSortOrder.newestFirst,
        ));

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
      },
    );

    testWidgets(
      'changing cloudSortOrderProvider refetches both tabs and reorders items',
      (tester) async {
        final repo = _RecordingCloudIndexRepository(
          audios: [
            _audioItem(
              id: 'a-old',
              title: 'Zulu Audio',
              updatedAt: DateTime.utc(2026, 1, 1),
            ),
            _audioItem(
              id: 'a-new',
              title: 'Alpha Audio',
              updatedAt: DateTime.utc(2026, 1, 5),
            ),
          ],
          videos: [
            _videoItem(
              id: 'v-old',
              title: 'Zulu Video',
              updatedAt: DateTime.utc(2026, 1, 1),
            ),
            _videoItem(
              id: 'v-new',
              title: 'Alpha Video',
              updatedAt: DateTime.utc(2026, 1, 5),
            ),
          ],
        );
        final stateKey = GlobalKey<CloudLibraryBodyState>();
        await tester.pumpWidget(
          _harness(
            stateKey: stateKey,
            initialTabIndex: 1,
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
              playerControllerProvider.overrideWith(_NullPlayerController.new),
              cloudIndexRepositoryProvider.overrideWithValue(repo),
              cloudAddToLibraryProvider.overrideWithValue(
                CloudAddToLibrary(db),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        final container = ProviderScope.containerOf(
          tester.element(find.byType(CloudLibraryBody)),
          listen: false,
        );
        repo.audioCalls.clear();
        repo.videoCalls.clear();

        container
            .read(cloudSortOrderProvider.notifier)
            .setOrder(CloudSortOrder.oldestFirst);
        await tester.pumpAndSettle();

        expect(repo.audioCalls, [
          (page: 1, sortOrder: CloudSortOrder.oldestFirst),
        ]);
        expect(repo.videoCalls, [
          (page: 1, sortOrder: CloudSortOrder.oldestFirst),
        ]);

        final zuluY = tester.getTopLeft(find.text('Zulu Audio')).dy;
        final alphaY = tester.getTopLeft(find.text('Alpha Audio')).dy;
        expect(zuluY, lessThan(alphaY));

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
      },
    );

    testWidgets(
      'paginates page 1 then page 2 on scroll and stops on duplicate-only page',
      (tester) async {
        final page1 = List<RemoteLibraryItem>.generate(
          kCloudIndexPageSize,
          (i) => _audioItem(
            id: 'a-$i',
            title: 'Audio $i',
            updatedAt: DateTime.utc(2026, 1, 1).add(Duration(minutes: i)),
          ),
        );
        final repo = _PagedAudioCloudRepository(page1);
        final stateKey = GlobalKey<CloudLibraryBodyState>();
        await tester.pumpWidget(
          _harness(
            stateKey: stateKey,
            initialTabIndex: 1,
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
              playerControllerProvider.overrideWith(_NullPlayerController.new),
              cloudIndexRepositoryProvider.overrideWithValue(repo),
              cloudAddToLibraryProvider.overrideWithValue(
                CloudAddToLibrary(db),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        stateKey.currentState!.refreshActiveTab();
        await tester.pumpAndSettle();

        expect(repo.requestedPages, [1]);

        final scrollable = tester.state<ScrollableState>(
          find.descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          ),
        );
        scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
        await tester.pumpAndSettle();

        expect(repo.requestedPages, [1, 2]);

        scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
        await tester.pumpAndSettle();

        expect(repo.requestedPages, [1, 2]);

        scrollable.position.jumpTo(0);
        await tester.pumpAndSettle();

        final newestY = tester.getTopLeft(find.text('Audio 199')).dy;
        final prevY = tester.getTopLeft(find.text('Audio 198')).dy;
        expect(newestY, lessThan(prevY));

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
      },
    );

    testWidgets('failed sort-change reset preserves existing items', (
      tester,
    ) async {
      final repo = _FailOnSecondCallCloudRepository(
        audios: [
          _audioItem(
            id: 'a-1',
            title: 'Kept Audio',
            updatedAt: DateTime.utc(2026, 1, 5),
          ),
        ],
      );
      final stateKey = GlobalKey<CloudLibraryBodyState>();
      await tester.pumpWidget(
        _harness(
          stateKey: stateKey,
          initialTabIndex: 1,
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
            playerControllerProvider.overrideWith(_NullPlayerController.new),
            cloudIndexRepositoryProvider.overrideWithValue(repo),
            cloudAddToLibraryProvider.overrideWithValue(CloudAddToLibrary(db)),
          ],
        ),
      );
      await tester.pumpAndSettle();
      stateKey.currentState!.refreshActiveTab();
      await tester.pumpAndSettle();
      expect(find.text('Kept Audio'), findsOneWidget);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(CloudLibraryBody)),
        listen: false,
      );
      repo.failRequests = true;
      container
          .read(cloudSortOrderProvider.notifier)
          .setOrder(CloudSortOrder.oldestFirst);
      await tester.pumpAndSettle();

      expect(find.text('Kept Audio'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets(
      'pagination failure keeps page 1 items and renders inline retry footer',
      (tester) async {
        final page1 = List<RemoteLibraryItem>.generate(
          kCloudIndexPageSize,
          (i) => _audioItem(
            id: 'p-$i',
            title: 'Track $i',
            updatedAt: DateTime.utc(2026, 1, 1).add(Duration(minutes: i)),
          ),
        );
        final repo = _FailPage2CloudRepository(page1);
        final stateKey = GlobalKey<CloudLibraryBodyState>();
        await tester.pumpWidget(
          _harness(
            stateKey: stateKey,
            initialTabIndex: 1,
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
              playerControllerProvider.overrideWith(_NullPlayerController.new),
              cloudIndexRepositoryProvider.overrideWithValue(repo),
              cloudAddToLibraryProvider.overrideWithValue(
                CloudAddToLibrary(db),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        stateKey.currentState!.refreshActiveTab();
        await tester.pumpAndSettle();

        final scrollable = tester.state<ScrollableState>(
          find.descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          ),
        );
        scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
        await tester.pumpAndSettle();
        scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
        await tester.pumpAndSettle();

        expect(find.text("Couldn't load more items."), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);

        repo.failPage2 = false;
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();

        expect(find.text("Couldn't load more items."), findsNothing);
        expect(repo.page2Attempts, 2);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
      },
    );

    testWidgets(
      'tapping non-downloaded Cloud video shows adding scrim, adds to library, and opens player',
      (tester) async {
        final addGate = Completer<void>();
        addTearDown(() {
          if (!addGate.isCompleted) addGate.complete();
        });
        final fakeAdd = _GatedCloudAddToLibrary(db, addGate);
        final stateKey = GlobalKey<CloudLibraryBodyState>();
        final router = GoRouter(
          initialLocation: '/cloud',
          routes: [
            GoRoute(
              path: '/cloud',
              builder: (_, _) => Scaffold(
                body: DefaultTabController(
                  length: 2,
                  child: Builder(
                    builder: (ctx) => CloudLibraryBody(
                      key: stateKey,
                      tabController: DefaultTabController.of(ctx),
                    ),
                  ),
                ),
              ),
            ),
            GoRoute(
              path: '/player/:mediaId',
              builder: (_, state) => Scaffold(
                body: Text('Opened:${state.pathParameters['mediaId']}'),
              ),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: signedInOverrides(
              videos: [_videoItem(id: 'v-remote', title: 'Remote Talk')],
              addToLibrary: fakeAdd,
            ),
            child: MaterialApp.router(
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        stateKey.currentState!.refreshActiveTab();
        await tester.pumpAndSettle();

        expect(find.text('Remote Talk'), findsOneWidget);
        expect(find.text('Video'), findsNothing);
        expect(find.byType(MediaCardGlassIconButton), findsOneWidget);

        await tester.tap(find.text('Remote Talk'));
        await tester.pump();

        expect(find.byType(MediaCardAddingScrim), findsOneWidget);
        expect(fakeAdd.addedIds, ['v-remote']);

        addGate.complete();
        await tester.pumpAndSettle();

        expect(find.text('Opened:v-remote'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
      },
    );
  });
}

class _GatedCloudAddToLibrary extends CloudAddToLibrary {
  _GatedCloudAddToLibrary(super.db, this.gate);

  final Completer<void> gate;
  final List<String> addedIds = [];

  @override
  Future<void> add(RemoteLibraryItem item) async {
    addedIds.add(item.id);
    await gate.future;
  }
}

class _FailPage2CloudRepository extends CloudIndexRepository {
  _FailPage2CloudRepository(this._page1)
    : super(
        audioApi: AudioApi(_dummyClient()),
        videoApi: VideoApi(_dummyClient()),
      );

  final List<RemoteLibraryItem> _page1;
  bool failPage2 = true;
  int page2Attempts = 0;

  @override
  Future<List<RemoteLibraryItem>> fetchAudios({
    int page = 1,
    CloudSortOrder sortOrder = CloudSortOrder.defaultOrder,
  }) async {
    if (page == 1) return _page1;
    page2Attempts++;
    if (failPage2) throw StateError('page 2 failed');
    return const [];
  }

  @override
  Future<List<RemoteLibraryItem>> fetchVideos({
    int page = 1,
    CloudSortOrder sortOrder = CloudSortOrder.defaultOrder,
  }) async => const [];
}

class _ThrowingCloudAddToLibrary extends CloudAddToLibrary {
  _ThrowingCloudAddToLibrary(super.db);

  @override
  Future<void> add(RemoteLibraryItem item) async {
    throw StateError('add failed');
  }
}

class _GatedCloudIndexRepository extends CloudIndexRepository {
  _GatedCloudIndexRepository(this.firstVideoGate)
    : super(
        audioApi: AudioApi(_dummyClient()),
        videoApi: VideoApi(_dummyClient()),
      );

  final Completer<List<RemoteLibraryItem>> firstVideoGate;
  int videoCalls = 0;

  @override
  Future<List<RemoteLibraryItem>> fetchAudios({
    int page = 1,
    CloudSortOrder sortOrder = CloudSortOrder.defaultOrder,
  }) async => const [];

  @override
  Future<List<RemoteLibraryItem>> fetchVideos({
    int page = 1,
    CloudSortOrder sortOrder = CloudSortOrder.defaultOrder,
  }) async {
    videoCalls++;
    if (videoCalls == 1) return firstVideoGate.future;
    return [_videoItem(id: 'fresh', title: 'Fresh Video')];
  }
}

class _ThrowingCloudIndexRepository extends CloudIndexRepository {
  _ThrowingCloudIndexRepository()
    : super(
        audioApi: AudioApi(_dummyClient()),
        videoApi: VideoApi(_dummyClient()),
      );

  @override
  Future<List<RemoteLibraryItem>> fetchAudios({
    int page = 1,
    CloudSortOrder sortOrder = CloudSortOrder.defaultOrder,
  }) async {
    throw StateError('network error');
  }

  @override
  Future<List<RemoteLibraryItem>> fetchVideos({
    int page = 1,
    CloudSortOrder sortOrder = CloudSortOrder.defaultOrder,
  }) async {
    throw StateError('network error');
  }
}

class _RecordingCloudIndexRepository extends CloudIndexRepository {
  _RecordingCloudIndexRepository({
    this.audios = const [],
    this.videos = const [],
  }) : super(
         audioApi: AudioApi(_dummyClient()),
         videoApi: VideoApi(_dummyClient()),
       );

  final List<RemoteLibraryItem> audios;
  final List<RemoteLibraryItem> videos;
  final List<({int page, CloudSortOrder sortOrder})> audioCalls = [];
  final List<({int page, CloudSortOrder sortOrder})> videoCalls = [];

  @override
  Future<List<RemoteLibraryItem>> fetchAudios({
    int page = 1,
    CloudSortOrder sortOrder = CloudSortOrder.defaultOrder,
  }) async {
    audioCalls.add((page: page, sortOrder: sortOrder));
    return audios;
  }

  @override
  Future<List<RemoteLibraryItem>> fetchVideos({
    int page = 1,
    CloudSortOrder sortOrder = CloudSortOrder.defaultOrder,
  }) async {
    videoCalls.add((page: page, sortOrder: sortOrder));
    return videos;
  }
}

class _PagedAudioCloudRepository extends CloudIndexRepository {
  _PagedAudioCloudRepository(this._page1)
    : super(
        audioApi: AudioApi(_dummyClient()),
        videoApi: VideoApi(_dummyClient()),
      );

  final List<RemoteLibraryItem> _page1;
  final List<int> requestedPages = [];

  @override
  Future<List<RemoteLibraryItem>> fetchAudios({
    int page = 1,
    CloudSortOrder sortOrder = CloudSortOrder.defaultOrder,
  }) async {
    requestedPages.add(page);
    return _page1;
  }

  @override
  Future<List<RemoteLibraryItem>> fetchVideos({
    int page = 1,
    CloudSortOrder sortOrder = CloudSortOrder.defaultOrder,
  }) async => const [];
}

class _FailOnSecondCallCloudRepository extends CloudIndexRepository {
  _FailOnSecondCallCloudRepository({this.audios = const []})
    : super(
        audioApi: AudioApi(_dummyClient()),
        videoApi: VideoApi(_dummyClient()),
      );

  final List<RemoteLibraryItem> audios;
  bool failRequests = false;

  @override
  Future<List<RemoteLibraryItem>> fetchAudios({
    int page = 1,
    CloudSortOrder sortOrder = CloudSortOrder.defaultOrder,
  }) async {
    if (failRequests) throw StateError('network error');
    return audios;
  }

  @override
  Future<List<RemoteLibraryItem>> fetchVideos({
    int page = 1,
    CloudSortOrder sortOrder = CloudSortOrder.defaultOrder,
  }) async {
    if (failRequests) throw StateError('network error');
    return const [];
  }
}
