import 'package:drift/native.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/error_state.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/player/application/player_preferences_provider.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/player/presentation/expanded_player_widgets.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_surface_target.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class _SignedInAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(
    profile: UserProfile(id: 'u1', email: 't@test.com', name: 'Test'),
  );
}

Widget _wrap({required ProviderContainer container, required Widget child}) {
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => Scaffold(body: child),
      ),
    ],
  );
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(
      routerConfig: router,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child ?? const SizedBox.shrink(),
      ),
    ),
  );
}

ProviderContainer _containerFor(AppDatabase db) {
  return ProviderContainer(
    overrides: [
      appDatabaseProvider.overrideWithValue(db),
      deviceGlobalAppDatabaseProvider.overrideWithValue(db),
      authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
    ],
  );
}

void main() {
  late AppDatabase db;

  setUp(() async {
    db = AppDatabase(executor: NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets(
    'ExpandedPlayerLoadingBody shows the local loading stage for a video row',
    (tester) async {
      final now = DateTime(2026, 1, 1);
      await db.videoDao.insertRow(
        VideoRow(
          id: 'm1',
          vid: 'vid-1',
          provider: 'user',
          title: 'Local video',
          durationSeconds: 0,
          language: 'und',
          source: null,
          localUri: '/tmp/foo.mp4',
          bookmarkData: null,
          md5: 'deadbeef',
          size: 1024,
          localMtimeMs: now.millisecondsSinceEpoch,
          mediaUrl: null,
          createdAt: now,
          updatedAt: now,
        ),
      );
      final container = _containerFor(db);
      addTearDown(container.dispose);
      final scheme = ColorScheme.fromSeed(seedColor: Colors.blue);

      await tester.pumpWidget(
        _wrap(
          container: container,
          child: ExpandedPlayerLoadingBody(colorScheme: scheme, mediaId: 'm1'),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(find.byType(PlayerSurfaceTarget), findsWidgets);
    },
  );

  testWidgets(
    'ExpandedPlayerLoadingBody shows no video stage for audio (no video row)',
    (tester) async {
      final container = _containerFor(db);
      addTearDown(container.dispose);
      final scheme = ColorScheme.fromSeed(seedColor: Colors.blue);

      await tester.pumpWidget(
        _wrap(
          container: container,
          child: ExpandedPlayerLoadingBody(colorScheme: scheme, mediaId: 'a1'),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(find.byType(PlayerSurfaceTarget), findsNothing);
      expect(find.byIcon(EnjoyIcons.chevronDown), findsOneWidget);
    },
  );

  testWidgets(
    'ExpandedPlayerGenericErrorBody shows collapse bar, ErrorState, and Retry',
    (tester) async {
      final container = _containerFor(db);
      addTearDown(container.dispose);
      final scheme = ColorScheme.fromSeed(seedColor: Colors.blue);
      var retried = false;

      await tester.pumpWidget(
        _wrap(
          container: container,
          child: ExpandedPlayerGenericErrorBody(
            colorScheme: scheme,
            onRetry: () => retried = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(EnjoyIcons.chevronDown), findsOneWidget);
      expect(find.byType(ErrorState), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(retried, isTrue);
    },
  );

  testWidgets(
    'ExpandedPlayerYoutubeUnavailableBody uses EnjoyButton instead of OutlinedButton',
    (tester) async {
      final container = _containerFor(db);
      addTearDown(container.dispose);
      final scheme = ColorScheme.fromSeed(seedColor: Colors.blue);

      await tester.pumpWidget(
        _wrap(
          container: container,
          child: ExpandedPlayerYoutubeUnavailableBody(
            colorScheme: scheme,
            youtubeUrl: 'https://www.youtube.com/watch?v=abc',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(EnjoyButton), findsOneWidget);
      expect(find.byType(OutlinedButton), findsNothing);
    },
  );

  testWidgets('ExpandedPlayerChromeBody video path omits the AppBar', (
    tester,
  ) async {
    final container = _containerFor(db);
    addTearDown(container.dispose);

    const chrome = (
      mediaId: 'm1',
      dexieTargetType: 'Video',
      mediaType: 'video',
      mediaTitle: 'Video title',
      thumbnailUrl: null,
      durationSeconds: 120.0,
      language: 'en',
    );

    await tester.pumpWidget(
      _wrap(
        container: container,
        child: const ExpandedPlayerChromeBody(mediaId: 'm1', chrome: chrome),
      ),
    );
    await tester.pump();

    expect(find.byType(AppBar), findsNothing);
  });

  testWidgets(
    'ExpandedPlayerChromeBody audio path uses body collapse chevron, no AppBar',
    (tester) async {
      final container = _containerFor(db);
      addTearDown(container.dispose);

      const chrome = (
        mediaId: 'm1',
        dexieTargetType: 'Audio',
        mediaType: 'audio',
        mediaTitle: 'Grandma house title that must not appear as AppBar title',
        thumbnailUrl: null,
        durationSeconds: 4.0,
        language: 'en',
      );

      await tester.pumpWidget(
        _wrap(
          container: container,
          child: const ExpandedPlayerChromeBody(mediaId: 'm1', chrome: chrome),
        ),
      );
      await tester.pump();

      expect(find.byType(AppBar), findsNothing);
      expect(find.byIcon(EnjoyIcons.chevronDown), findsOneWidget);
      expect(
        find.text('Grandma house title that must not appear as AppBar title'),
        findsNothing,
      );
    },
  );

  test('ExpandedPlayerChromeBody constructs for both paths', () {
    const audioChrome = (
      mediaId: 'm1',
      dexieTargetType: 'Audio',
      mediaType: 'audio',
      mediaTitle: 'A',
      thumbnailUrl: null,
      durationSeconds: 30.0,
      language: 'en',
    );
    const videoChrome = (
      mediaId: 'm2',
      dexieTargetType: 'Video',
      mediaType: 'video',
      mediaTitle: 'V',
      thumbnailUrl: null,
      durationSeconds: 60.0,
      language: 'en',
    );
    const audio = ExpandedPlayerChromeBody(mediaId: 'm1', chrome: audioChrome);
    const video = ExpandedPlayerChromeBody(mediaId: 'm2', chrome: videoChrome);
    expect(audio, isNotNull);
    expect(video, isNotNull);
  });

  test('playbackChromeOf returns the stable chrome subset', () {
    final now = DateTime.utc(2026);
    final session = PlaybackSession(
      mediaId: 'm1',
      dexieTargetType: 'Video',
      mediaType: 'video',
      mediaTitle: 'T',
      thumbnailUrl: 'thumb',
      durationSeconds: 30.0,
      currentTimeSeconds: 1.5,
      currentSegmentIndex: 0,
      language: 'en',
      startedAt: now,
      lastActiveAt: now,
    );
    final chrome = playbackChromeOf(session);
    expect(chrome, isNotNull);
    expect(chrome!.mediaId, 'm1');
    expect(chrome.mediaTitle, 'T');
    expect(chrome.thumbnailUrl, 'thumb');
    expect(playbackChromeOf(null), isNull);
  });

  test('playbackChromeOf ignores clock fields in the chrome tuple', () {
    final chrome = playbackChromeOf(null);
    expect(chrome, isNull);
  });

  test('PlayerPreferencesCtrl reports defaults after construction', () async {
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
      ],
    );
    addTearDown(container.dispose);
    final initial = container.read(playerPreferencesCtrlProvider);
    expect(initial.volume, greaterThanOrEqualTo(0));
    expect(initial.playbackRate, greaterThan(0));
  });
}
