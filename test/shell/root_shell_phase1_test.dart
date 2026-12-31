import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:drift/native.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_bottom_nav.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_chrome_icon.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/discover/application/discover_providers.dart';
import 'package:enjoy_player/features/library/application/continue_practice_provider.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/application/player_engine_test_double_provider.dart';
import 'package:enjoy_player/features/player/application/player_state_providers.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_dock.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';
import 'package:enjoy_player/features/sync/application/sync_controller.dart';
import 'package:enjoy_player/features/transcript/application/all_transcripts_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_blur_mode_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_fetch_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:enjoy_player/features/transcript/domain/transcript_fetch_status.dart';
import 'package:enjoy_player/features/transcript/domain/transcript_track.dart';
import 'package:enjoy_player/features/update/application/update_controller.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_review_session.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/shell/root_shell.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../fakes/fakes.dart';
import '../helpers/chrome_icon_finders.dart';

const _kMediaId = 'shell-phase1-media';

PlaybackSession _session() {
  final now = DateTime(2026, 1, 1);
  return PlaybackSession(
    mediaId: _kMediaId,
    dexieTargetType: 'Audio',
    mediaType: 'audio',
    mediaTitle: 'Phase 1 Session',
    durationSeconds: 120,
    currentTimeSeconds: 0,
    currentSegmentIndex: 0,
    language: 'en',
    startedAt: now,
    lastActiveAt: now,
  );
}

class _NullPlayerController extends PlayerController {
  @override
  PlaybackSession? build() => null;
}

class _SessionPlayerController extends PlayerController {
  _SessionPlayerController(this._session);

  final PlaybackSession _session;

  @override
  PlaybackSession? build() => _session;
}

class _BlurOff extends TranscriptBlurMode {
  @override
  bool build() => false;
}

List<Override> _overrides(
  AppDatabase db, {
  PlaybackSession? session,
  FakePlayerEngine? engine,
}) {
  final overrides = <Override>[
    appDatabaseProvider.overrideWithValue(db),
    deviceGlobalAppDatabaseProvider.overrideWithValue(db),
    continuePracticeResumeProvider.overrideWith((ref) => null),
    syncCtrlProvider.overrideWithValue(0),
    discoverFeedRefreshSchedulerProvider.overrideWithValue(0),
    updateAvailableBadgeProvider.overrideWithValue(false),
    subscriptionStatusProvider.overrideWith(
      (ref) async => const SubscriptionStatus(
        subscriptionActive: false,
        subscriptionTier: SubscriptionTier.free,
      ),
    ),
    vocabularyReviewSessionProvider.overrideWith(
      FakeVocabularyReviewSession.new,
    ),
  ];

  if (session == null) {
    overrides.add(
      playerControllerProvider.overrideWith(_NullPlayerController.new),
    );
  } else {
    overrides.addAll([
      playerEngineTestDoubleProvider.overrideWithValue(
        engine ?? FakePlayerEngine(),
      ),
      playerControllerProvider.overrideWith(
        () => _SessionPlayerController(session),
      ),
      transcriptHasLinesForMediaProvider(session.mediaId)
          .overrideWith((ref) => Stream.value(false)),
      playerIsPlayingProvider.overrideWith((ref) => Stream.value(false)),
      playerIsBufferingProvider.overrideWith((ref) => Stream.value(false)),
      allTranscriptsForMediaProvider(session.mediaId)
          .overrideWith((ref) => Stream.value(const <TranscriptTrack>[])),
      transcriptFetchCtrlProvider(session.mediaId).overrideWithValue(
        const TranscriptFetchUiState(status: TranscriptFetchStatus.idle),
      ),
      transcriptBlurModeProvider.overrideWith(_BlurOff.new),
    ]);
  }
  return overrides;
}

void _shellTest(String description, Future<void> Function(WidgetTester) body) {
  testWidgets(description, (tester) async {
    try {
      await body(tester);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    }
  });
}

Future<void> _pumpShell(
  WidgetTester tester, {
  required GoRouter router,
  required List<Override> overrides,
  Size surface = const Size(400, 900),
  EdgeInsets viewPadding = EdgeInsets.zero,
}) async {
  addTearDown(router.dispose);
  tester.view.physicalSize = surface;
  tester.view.devicePixelRatio = 1.0;
  tester.view.padding = FakeViewPadding(
    left: viewPadding.left,
    top: viewPadding.top,
    right: viewPadding.right,
    bottom: viewPadding.bottom,
  );
  tester.view.viewPadding = FakeViewPadding(
    left: viewPadding.left,
    top: viewPadding.top,
    right: viewPadding.right,
    bottom: viewPadding.bottom,
  );
  addTearDown(tester.view.reset);

  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp.router(
        theme: ThemeData(
          colorScheme: scheme,
          extensions: [EnjoyThemeTokens.build(scheme)],
        ),
        locale: const Locale('en', 'US'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late FakePlayerEngine engine;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
    engine = FakePlayerEngine();
  });

  tearDown(() async {
    await db.close();
    await engine.dispose();
  });

  _shellTest(
    'removes bottom MediaQuery padding inside mobile child while preserving top SafeArea removal',
    (tester) async {
      EdgeInsets? childPadding;
      final router = GoRouter(
        initialLocation: '/craft',
        routes: [
          ShellRoute(
            builder: (context, state, child) => RootShell(child: child),
            routes: [
              GoRoute(
                path: '/craft',
                builder: (_, _) => Builder(
                  builder: (context) {
                    childPadding = MediaQuery.paddingOf(context);
                    return const Scaffold(body: Text('craft-child'));
                  },
                ),
              ),
            ],
          ),
        ],
      );

      await _pumpShell(
        tester,
        router: router,
        overrides: _overrides(db),
        viewPadding: const EdgeInsets.only(top: 44, bottom: 34),
      );

      expect(find.text('craft-child'), findsOneWidget);
      expect(childPadding, isNotNull);
      expect(childPadding!.top, 0);
      expect(childPadding!.bottom, 0);
    },
  );

  _shellTest(
    'sets extendBody false for playerWithTransport so player body terminates above PlayerDock',
    (tester) async {
      final router = GoRouter(
        initialLocation: '/player/$_kMediaId',
        routes: [
          ShellRoute(
            builder: (context, state, child) => RootShell(child: child),
            routes: [
              GoRoute(
                path: '/player/:mediaId',
                builder: (_, _) => const SizedBox.expand(
                  key: ValueKey<String>('player-body'),
                  child: ColoredBox(color: Colors.transparent),
                ),
              ),
            ],
          ),
        ],
      );

      await _pumpShell(
        tester,
        router: router,
        overrides: _overrides(db, session: _session(), engine: engine),
      );

      final shellScaffolds = tester
          .widgetList<Scaffold>(find.byType(Scaffold))
          .where((s) => s.bottomNavigationBar != null)
          .toList();
      expect(shellScaffolds, hasLength(1));
      expect(shellScaffolds.first.extendBody, isFalse);

      final bodyRect = tester.getRect(
        find.byKey(const ValueKey<String>('player-body')),
      );
      final dockRect = tester.getRect(find.byType(PlayerDock));
      expect(bodyRect.bottom, lessThanOrEqualTo(dockRect.top + 0.01));
    },
  );

  _shellTest(
    'keeps Profile selected on /pronunciation and uses libraryNavFill for Library destination',
    (tester) async {
      final router = GoRouter(
        initialLocation: kPronunciationRoutePath,
        routes: [
          ShellRoute(
            builder: (context, state, child) => RootShell(child: child),
            routes: [
              GoRoute(
                path: kPronunciationRoutePath,
                builder: (_, _) => const Scaffold(body: Text('pronunciation')),
              ),
            ],
          ),
        ],
      );

      await _pumpShell(tester, router: router, overrides: _overrides(db));

      expect(find.text('pronunciation'), findsOneWidget);
      expect(findFilledChromeIcon(EnjoyChromeGlyph.user), findsOneWidget);

      final nav = tester.widget<EnjoyBottomNav>(find.byType(EnjoyBottomNav));
      expect(nav.destinations[1].selectedIcon, EnjoyIcons.libraryNavFill);
    },
  );
}
