import 'dart:async';
import 'dart:convert';

import 'package:enjoy_player/core/analytics/analytics.dart';
import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_drag_handle.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/data/api/services/ai/pronounce_api.dart';
import 'package:enjoy_player/features/pronounce/application/pronounce_audio_engine.dart';
import 'package:enjoy_player/features/pronounce/application/pronounce_playback_controller.dart';
import 'package:enjoy_player/features/today_five/application/today_five_provider.dart';
import 'package:enjoy_player/features/today_five/domain/today_five_plan.dart';
import 'package:enjoy_player/features/today_five/presentation/today_five_card.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

const _plan = TodayFivePlan(
  dateKey: 20261223,
  usedSampleFallback: false,
  items: [
    TodayFiveItem(
      id: 'i1',
      slot: TodayFiveSlotKind.yesterday,
      text: 'Line one from yesterday',
      secondaryText: 'Yesterday hint',
    ),
    TodayFiveItem(
      id: 'i2',
      slot: TodayFiveSlotKind.struggle,
      text: 'Line two needs work',
      score: 64,
    ),
    TodayFiveItem(
      id: 'i3',
      slot: TodayFiveSlotKind.fresh,
      text: 'Line three is new',
    ),
  ],
);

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

void main() {
  testWidgets(
    'TodayFiveCard launches session supporting skip, listen-only, and summary',
    (tester) async {
      final analytics = _SpyAnalytics();
      final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            analyticsProvider.overrideWithValue(analytics),
            todayFivePlanProvider.overrideWith((ref) async => _plan),
          ],
          child: MaterialApp(
            theme: ThemeData(
              colorScheme: scheme,
              extensions: [EnjoyThemeTokens.build(scheme)],
            ),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: Center(child: TodayFiveCard())),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('today-five-cta')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey<String>('today-five-cta')));
      await tester.pumpAndSettle();

      expect(find.text('1 / 3'), findsOneWidget);
      expect(find.text('Line one from yesterday'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('today-five-next')));
      await tester.pumpAndSettle();

      expect(find.text('2 / 3'), findsOneWidget);
      expect(find.text('Line two needs work'), findsOneWidget);
      expect(find.text('Previous score: 64'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('today-five-skip')));
      await tester.pumpAndSettle();

      expect(find.text('3 / 3'), findsOneWidget);
      expect(find.text('Line three is new'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('today-five-listen-only')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Listened · Next'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('today-five-next')));
      await tester.pumpAndSettle();

      expect(find.text("Today's set complete"), findsOneWidget);
      expect(find.text('Spoken'), findsOneWidget);
      expect(find.text('Listened'), findsOneWidget);
      expect(find.text('Skipped'), findsOneWidget);
      expect(
        analytics.captures.map((e) => e.name),
        containsAllInOrder([
          AnalyticsEvents.todayFiveMinExposed,
          AnalyticsEvents.todayFiveMinStarted,
          AnalyticsEvents.todayFiveMinCompleted,
        ]),
      );
      final completedProps = analytics.captures
          .lastWhere((e) => e.name == AnalyticsEvents.todayFiveMinCompleted)
          .properties!;
      expect(completedProps[AnalyticsEvents.propItemsCompleted], 2);
      expect(
        completedProps[AnalyticsEvents.propMode],
        AnalyticsEvents.modeListenOnly,
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('today-five-summary-done')),
      );
      await tester.pumpAndSettle();
      expect(find.text("Today's set complete"), findsNothing);
    },
  );

  testWidgets(
    'Open in Craft pops the sheet and navigates using the host context',
    (tester) async {
      const craftPlan = TodayFivePlan(
        dateKey: 20261223,
        usedSampleFallback: false,
        items: [
          TodayFiveItem(
            id: 'craft:c1',
            slot: TodayFiveSlotKind.yesterday,
            text: 'I was wondering if you could give me a hand.',
            craftEntryId: 'c1',
          ),
        ],
      );
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) =>
                const Scaffold(body: Center(child: TodayFiveCard())),
          ),
          GoRoute(
            path: '/craft',
            builder: (_, _) => const Scaffold(body: Text('craft-host-target')),
          ),
        ],
      );
      addTearDown(router.dispose);
      final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            todayFivePlanProvider.overrideWith((ref) async => craftPlan),
          ],
          child: MaterialApp.router(
            routerConfig: router,
            theme: ThemeData(
              colorScheme: scheme,
              extensions: [EnjoyThemeTokens.build(scheme)],
            ),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('today-five-cta')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('today-five-open-source')),
      );
      await tester.pumpAndSettle();

      expect(find.text('craft-host-target'), findsOneWidget);
      expect(router.state.uri.path, '/craft');
    },
  );

  testWidgets(
    'desktop launches centered Dialog with wide banner, phone uses bottom sheet with Play Original',
    (tester) async {
      final spyEngine = _SpyPronounceEngine();
      final requestedTexts = <String>[];
      final spyApi = _stubPronounceApi(
        onRequest: requestedTexts.add,
        audioUrl: 'https://example.test/line-one.mp3',
      );
      final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));

      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            todayFivePlanProvider.overrideWith((ref) async => _plan),
            pronounceApiProvider.overrideWithValue(spyApi),
            pronounceAudioEngineFactoryProvider.overrideWithValue(
              () => spyEngine,
            ),
          ],
          child: MaterialApp(
            theme: ThemeData(
              colorScheme: scheme,
              extensions: [EnjoyThemeTokens.build(scheme)],
            ),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(
              body: Padding(
                padding: EdgeInsets.all(24),
                child: TodayFiveCard(wide: true, bottomSpacing: 20),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('today-five-banner')),
        findsOneWidget,
      );
      final lineCountText = tester.widget<Text>(find.text('3 lines'));
      expect(lineCountText.style?.fontFamily, isNot(kGeistMonoFamily));
      expect(
        lineCountText.style?.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
      await tester.tap(find.byKey(const ValueKey<String>('today-five-cta')));
      await tester.pumpAndSettle();

      expect(find.byType(Dialog), findsOneWidget);
      expect(find.byType(PaddedSheetDragHandle), findsNothing);

      await tester.tap(
        find.byKey(const ValueKey<String>('today-five-play-original')),
      );
      await tester.pumpAndSettle();
      expect(requestedTexts, ['Line one from yesterday']);
      expect(spyEngine.playedUrls, ['https://example.test/line-one.mp3']);
      expect(find.text('Pause'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('today-five-next')));
      await tester.pumpAndSettle();
      expect(spyEngine.stopCalls, greaterThanOrEqualTo(1));

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      tester.view.physicalSize = const Size(360, 640);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('today-five-cta')));
      await tester.pumpAndSettle();

      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(PaddedSheetDragHandle), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'TodayFiveCard emits zero height when empty even with bottomSpacing',
    (tester) async {
      final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            todayFivePlanProvider.overrideWith(
              (ref) async => const TodayFivePlan(
                dateKey: 20261223,
                usedSampleFallback: false,
                items: [],
              ),
            ),
          ],
          child: MaterialApp(
            theme: ThemeData(
              colorScheme: scheme,
              extensions: [EnjoyThemeTokens.build(scheme)],
            ),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(
              body: TodayFiveCard(wide: true, bottomSpacing: 20),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(TodayFiveCard)).height, 0);
    },
  );
}

PronounceApi _stubPronounceApi({
  required void Function(String text) onRequest,
  required String audioUrl,
}) {
  final client = ApiClient(
    httpClient: MockClient((request) async {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      onRequest(body['text'] as String);
      return http.Response(
        jsonEncode({
          'audio_url': audioUrl,
          'cached': false,
          'locale': body['locale'],
          'voice': 'en-US-JennyNeural',
          'format': 'mp3',
          'text': body['text'],
          'provider': 'azure',
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    }),
    getBaseUrl: () async => 'https://worker.example.com',
    getAccessToken: () async => 'tok',
  );
  return PronounceApi(client);
}

final class _SpyPronounceEngine implements PronounceAudioEngine {
  final StreamController<void> _complete = StreamController<void>.broadcast();
  final List<String> playedUrls = [];
  int stopCalls = 0;

  @override
  Stream<void> get onComplete => _complete.stream;

  @override
  Future<bool> playUrl(String url) async {
    playedUrls.add(url);
    return true;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
  }

  @override
  Future<void> dispose() async {
    await _complete.close();
  }
}
