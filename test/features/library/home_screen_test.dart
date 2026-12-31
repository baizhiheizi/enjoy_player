import 'package:enjoy_player/core/analytics/analytics.dart';
import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/community/application/active_users_provider.dart';
import 'package:enjoy_player/features/community/domain/active_user.dart';
import 'package:enjoy_player/features/library/application/continue_practice_provider.dart';
import 'package:enjoy_player/features/library/application/learning_statistics_provider.dart';
import 'package:enjoy_player/features/library/application/library_media_provider.dart';
import 'package:enjoy_player/features/library/domain/learning_statistics.dart';
import 'package:enjoy_player/features/library/domain/media.dart';
import 'package:enjoy_player/features/library/domain/practice_resume.dart';
import 'package:enjoy_player/features/library/presentation/home_screen.dart';
import 'package:enjoy_player/features/speech_dna/application/speech_dna_providers.dart';
import 'package:enjoy_player/features/speech_dna/domain/speech_dna_models.dart';
import 'package:enjoy_player/features/today_five/application/today_five_provider.dart';
import 'package:enjoy_player/features/today_five/domain/today_five_plan.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../fakes/fakes.dart';

final class _SpyAnalytics implements Analytics {
  final List<({String name, Map<String, Object>? properties})> captures = [];

  @override
  void capture(String name, {Map<String, Object>? properties}) =>
      captures.add((name: name, properties: properties));

  @override
  void screen(String name) {}

  @override
  void identify(String userId, {Map<String, Object>? userProperties}) {}

  @override
  void reset() {}

  @override
  void setEnabled(bool enabled) {}

  @override
  Future<T> flag<T extends Object>({
    required String key,
    required T fallback,
  }) async => fallback;

  @override
  Future<void> flush() async {}
}

class _SignedInAuthCtrl extends AuthCtrl {
  _SignedInAuthCtrl({this.name = 'A'});

  final String name;

  @override
  Future<AuthState> build() async => AuthSignedIn(
    profile: UserProfile(id: 'u1', email: 'a@b.com', name: name),
  );
}

Media _recent({required String id, required String title}) {
  final ts = DateTime.utc(2026, 2, 1);
  return Media(
    id: id,
    kind: MediaKind.video,
    title: title,
    sourceUri: 'file:///$id',
    durationMs: 60000,
    language: 'en-US',
    contentHash: id,
    fileSize: 1,
    createdAt: ts,
    updatedAt: ts,
  );
}

List<Override> _homeOverrides({
  List<Media> recents = const [],
  Stream<List<Media>>? streamOverride,
  PracticeResume? resume,
  List<TranscriptLine> resumeLines = const [],
  SpeechDnaOverview? speechDnaOverview,
  bool speechDnaError = false,
  String profileName = 'A',
}) {
  return [
    continuePracticeResumeProvider.overrideWith((ref) => resume),
    if (resume != null)
      transcriptLinesForMediaProvider(resume.media.id)
          .overrideWith((ref) => Stream.value(resumeLines)),
    authCtrlProvider.overrideWith(() => _SignedInAuthCtrl(name: profileName)),
    appPreferencesCtrlProvider.overrideWith(FakeAppPreferencesCtrl.new),
    libraryHomeRecentsProvider.overrideWith(
      (ref) => streamOverride ?? Stream.value(recents),
    ),
    learningStatisticsProvider.overrideWith(
      (ref) async => LearningStatistics.empty(),
    ),
    activeUsersProvider.overrideWith(
      (ref) async => const ActiveUsersResponse(users: [], count: 0),
    ),
    speechDnaOverviewProvider.overrideWith((ref) async {
      if (speechDnaError) throw StateError('offline');
      return speechDnaOverview;
    }),
    todayFivePlanProvider.overrideWith(
      (ref) async => const TodayFivePlan(
        dateKey: 20261223,
        usedSampleFallback: true,
        items: [
          TodayFiveItem(
            id: 'sample:s1',
            slot: TodayFiveSlotKind.sampleFallback,
            text: 'I was wondering if you could give me a hand for a minute.',
            isSample: true,
          ),
        ],
      ),
    ),
  ];
}

Widget _themedHomeWithRouter(
  GoRouter router, {
  List<Override> overrides = const [],
}) {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp.router(
      routerConfig: router,
      theme: ThemeData(
        colorScheme: scheme,
        extensions: [EnjoyThemeTokens.build(scheme)],
      ),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HomeScreen', () {
    testWidgets(
      "shows Today's Goal + Community cards even when recents is empty",
      (tester) async {
        final router = GoRouter(
          initialLocation: '/',
          routes: [
            GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
          ],
        );
        await tester.pumpWidget(
          _themedHomeWithRouter(router, overrides: _homeOverrides()),
        );
        await tester.pumpAndSettle();

        final l10n = await AppLocalizations.delegate.load(const Locale('en'));

        expect(find.text(l10n.homeEmptyTitle), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('today-five-cta')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('home-entry-sample')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('home-entry-craft')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('home-entry-own-media')),
          findsOneWidget,
        );

        expect(find.text(l10n.homeTodaysGoal.toUpperCase()), findsOneWidget);
        expect(find.text(l10n.communityToday.toUpperCase()), findsOneWidget);
      },
    );

    testWidgets('empty Home Craft entry path navigates to /craft', (
      tester,
    ) async {
      final analytics = _SpyAnalytics();
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
          GoRoute(
            path: '/craft',
            builder: (context, state) =>
                const Scaffold(body: Text('craft-entry-target')),
          ),
        ],
      );
      await tester.pumpWidget(
        _themedHomeWithRouter(
          router,
          overrides: [
            analyticsProvider.overrideWithValue(analytics),
            ..._homeOverrides(),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('home-entry-craft')));
      await tester.pumpAndSettle();

      expect(find.text('craft-entry-target'), findsOneWidget);
      expect(router.state.uri.path, '/craft');
      expect(
        analytics.captures.any(
          (e) =>
              e.name == AnalyticsEvents.onboardingEntrySelected &&
              e.properties?[AnalyticsEvents.propEntryPath] ==
                  AnalyticsEvents.entryPathCraft,
        ),
        isTrue,
      );
    });

    testWidgets('header overline renders the fresh long-date format', (
      tester,
    ) async {
      final before = DateTime.now();
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
        ],
      );
      await tester.pumpWidget(
        _themedHomeWithRouter(router, overrides: _homeOverrides()),
      );
      await tester.pumpAndSettle();
      final after = DateTime.now();

      final header = tester.widget<EditorialHeader>(
        find.byType(EditorialHeader),
      );
      final candidates = {
        DateFormat.MMMMEEEEd('en').format(before),
        DateFormat.MMMMEEEEd('en').format(after),
      };
      expect(candidates, contains(header.overline));
    });

    testWidgets('Craft action navigates to /craft', (tester) async {
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
          GoRoute(
            path: '/craft',
            builder: (context, state) =>
                const Scaffold(body: Text('craft-open')),
          ),
        ],
      );

      await tester.pumpWidget(
        _themedHomeWithRouter(router, overrides: _homeOverrides()),
      );
      await tester.pumpAndSettle();

      final l10n = await AppLocalizations.delegate.load(const Locale('en'));

      await tester.tap(find.widgetWithText(EnjoyButton, l10n.homeCraftAction));
      await tester.pumpAndSettle();

      expect(find.text('craft-open'), findsOneWidget);
      expect(router.state.uri.path, '/craft');
    });

    testWidgets('Continue practicing resumes the last session at its line', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final media = _recent(id: 'ferry', title: 'The Ferry at Six');
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
          GoRoute(
            path: '/player/:id',
            builder: (context, state) =>
                Text('player-${state.pathParameters['id']}'),
          ),
        ],
      );
      await tester.pumpWidget(
        _themedHomeWithRouter(
          router,
          overrides: _homeOverrides(
            recents: [media],
            resume: PracticeResume(
              media: media,
              positionMs: 4500,
              echoActive: true,
              lastActiveAt: DateTime.utc(2026, 2, 1),
              sessionId: 's1',
            ),
            resumeLines: const [
              TranscriptLine(text: 'First line.', startMs: 0, durationMs: 4000),
              TranscriptLine(
                text: 'Second line.',
                startMs: 4000,
                durationMs: 4000,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));

      expect(
        find.text(l10n.homeContinuePracticing.toUpperCase()),
        findsOneWidget,
      );
      expect(find.text('“Second line.”'), findsOneWidget);
      expect(find.textContaining(l10n.homeContinueLine(2, 2)), findsOneWidget);

      await tester.tap(find.text(l10n.homeContinueAction));
      await tester.pumpAndSettle();
      expect(find.text('player-ferry'), findsOneWidget);
    });

    testWidgets('recents grid leads with the last-practiced item', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
        ],
      );
      await tester.pumpWidget(
        _themedHomeWithRouter(
          router,
          overrides: _homeOverrides(
            recents: [
              _recent(id: 'practiced-1', title: 'Practiced talk'),
              _recent(id: 'other', title: 'Other item'),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));

      expect(find.text(l10n.homeContinuePracticing), findsNothing);
      expect(find.text(l10n.homeRecentMedia), findsOneWidget);
      expect(find.text('Practiced talk'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Practiced talk')).dx,
        lessThan(tester.getTopLeft(find.text('Other item')).dx),
      );
    });

    testWidgets('loading recents shimmer on one shared ticker', (tester) async {
      tester.view.physicalSize = const Size(1200, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
        ],
      );
      await tester.pumpWidget(
        _themedHomeWithRouter(
          router,
          overrides: _homeOverrides(
            recents: const [],
            streamOverride: const Stream<List<Media>>.empty(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));

      expect(find.byType(Skeleton), findsWidgets);
      expect(
        find.byType(SkeletonTickerHost),
        findsOneWidget,
        reason: 'the whole loading scroll view shares one shimmer clock',
      );
    });

    testWidgets(
      'hides Pronunciation Checkup card on insufficient sample or error',
      (tester) async {
        final router = GoRouter(
          initialLocation: '/',
          routes: [
            GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
          ],
        );
        await tester.pumpWidget(
          _themedHomeWithRouter(
            router,
            overrides: _homeOverrides(
              speechDnaOverview: const SpeechDnaOverview(
                status: SpeechDnaStatus.insufficientSample,
                language: 'en-US',
                currentSamples: 2,
                requiredSamples: 10,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('home-speech-dna-entry')),
          findsNothing,
        );

        await tester.pumpWidget(
          _themedHomeWithRouter(
            router,
            overrides: _homeOverrides(speechDnaError: true),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('home-speech-dna-entry')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'shows Pronunciation Checkup card when ready and navigates to /pronunciation',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final router = GoRouter(
          initialLocation: '/',
          routes: [
            GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
            GoRoute(
              path: '/pronunciation',
              builder: (context, state) =>
                  const Scaffold(body: Text('pronunciation-open')),
            ),
          ],
        );
        await tester.pumpWidget(
          _themedHomeWithRouter(
            router,
            overrides: _homeOverrides(
              speechDnaOverview: const SpeechDnaOverview(
                status: SpeechDnaStatus.ready,
                language: 'en-US',
                focus: SpeechDnaFocus(phoneme: 'θ', sampleCount: 10),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('home-speech-dna-entry')),
          findsOneWidget,
        );
        final l10n = await AppLocalizations.delegate.load(const Locale('en'));
        await tester.tap(find.text(l10n.speechDnaHomeOpenAction));
        await tester.pumpAndSettle();
        expect(find.text('pronunciation-open'), findsOneWidget);
        expect(router.state.uri.path, '/pronunciation');
      },
    );

    testWidgets('shows Pronunciation Checkup card when activeRound exists', (
      tester,
    ) async {
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
        ],
      );
      await tester.pumpWidget(
        _themedHomeWithRouter(
          router,
          overrides: _homeOverrides(
            speechDnaOverview: const SpeechDnaOverview(
              status: SpeechDnaStatus.insufficientSample,
              language: 'en-US',
              activeRound: SpeechDnaRound(
                id: 'r1',
                targetPhoneme: 'ð',
                status: SpeechDnaRoundStatus.inProgress,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('home-speech-dna-entry')),
        findsOneWidget,
      );
    });

    testWidgets(
      'header Import uses primary variant and scales long named greeting to 28px below 400px',
      (tester) async {
        tester.view.physicalSize = const Size(360, 760);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final router = GoRouter(
          initialLocation: '/',
          routes: [
            GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
          ],
        );
        await tester.pumpWidget(
          _themedHomeWithRouter(
            router,
            overrides: _homeOverrides(profileName: 'Alexander'),
          ),
        );
        await tester.pumpAndSettle();

        final l10n = await AppLocalizations.delegate.load(const Locale('en'));
        final importIcon = tester.widget<EnjoyIconButton>(
          find.byWidgetPredicate(
            (w) => w is EnjoyIconButton && w.tooltip == l10n.actionImport,
          ),
        );
        expect(importIcon.variant, EnjoyButtonVariant.primary);

        final header = tester.widget<EditorialHeader>(
          find.byType(EditorialHeader),
        );
        expect(header.compact, isTrue);
        final titleText = tester.widget<Text>(find.text(header.title));
        expect(titleText.style?.fontSize, 28);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('shows wide TodayFive banner on desktop when recents exist', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final media = _recent(id: 'm1', title: 'Lesson 1');
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
        ],
      );
      await tester.pumpWidget(
        _themedHomeWithRouter(
          router,
          overrides: _homeOverrides(
            recents: [media],
            resume: PracticeResume(
              media: media,
              positionMs: 1000,
              echoActive: false,
              lastActiveAt: DateTime.utc(2026, 2, 1),
              sessionId: 's1',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final bannerFinder = find.byKey(
        const ValueKey<String>('today-five-banner'),
      );
      expect(bannerFinder, findsOneWidget);
      expect(tester.getSize(bannerFinder).height, lessThanOrEqualTo(120));

      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      final importButton = tester.widget<EnjoyButton>(
        find.widgetWithText(EnjoyButton, l10n.actionImport),
      );
      expect(importButton.variant, EnjoyButtonVariant.primary);
    });

    testWidgets('uses mobile-specific empty hint copy on mobile platforms', (
      tester,
    ) async {
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
        ],
      );
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        await tester.pumpWidget(
          _themedHomeWithRouter(router, overrides: _homeOverrides()),
        );
        await tester.pumpAndSettle();
        expect(find.text(l10n.homeEmptyHintMobile), findsOneWidget);
        expect(find.text(l10n.homeEmptyHint), findsNothing);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets(
      'loading view mirrors overview band and uses AspectRatio grid skeletons',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final router = GoRouter(
          initialLocation: '/',
          routes: [
            GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
          ],
        );
        await tester.pumpWidget(
          _themedHomeWithRouter(
            router,
            overrides: _homeOverrides(
              streamOverride: const Stream<List<Media>>.empty(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));

        expect(
          find.byKey(const ValueKey<String>('home-loading-overview')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(SliverGrid),
            matching: find.byType(LayoutBuilder),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byType(SliverGrid),
            matching: find.byType(AspectRatio),
          ),
          findsWidgets,
        );
      },
    );
  });
}
