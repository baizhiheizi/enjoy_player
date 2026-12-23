import 'package:enjoy_player/core/analytics/analytics.dart';
import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/today_five/application/today_five_provider.dart';
import 'package:enjoy_player/features/today_five/domain/today_five_plan.dart';
import 'package:enjoy_player/features/today_five/presentation/today_five_card.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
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
}
