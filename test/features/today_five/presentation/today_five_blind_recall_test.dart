import 'dart:async';
import 'dart:io';

import 'package:enjoy_player/core/analytics/analytics.dart';
import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/audio/mic_capture_session.dart';
import 'package:enjoy_player/core/audio/mic_recorder.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/today_five/application/today_five_provider.dart';
import 'package:enjoy_player/features/today_five/domain/today_five_plan.dart';
import 'package:enjoy_player/features/today_five/presentation/today_five_card.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record/record.dart';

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

final class _StubMicRecorder implements MicRecorder {
  _StubMicRecorder({this.grantPermission = true});

  final bool grantPermission;
  String? _path;

  @override
  Future<bool> hasPermission() async => grantPermission;

  @override
  Future<void> start(RecordConfig config, {required String path}) async {
    _path = path;
    File(path).writeAsBytesSync(const [0, 1, 2, 3]);
  }

  @override
  Future<String?> stop() async => _path;

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}

  @override
  Future<void> dispose() async {}

  @override
  Stream<Amplitude> onAmplitudeChanged([Duration? interval]) =>
      const Stream.empty();
}

Future<void> _pumpCard(
  WidgetTester tester, {
  required TodayFivePlan plan,
  required _SpyAnalytics analytics,
  MicCaptureSession Function()? micFactory,
  Future<Directory> Function()? captureDir,
}) async {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        analyticsProvider.overrideWithValue(analytics),
        todayFivePlanProvider.overrideWith((ref) async => plan),
        if (micFactory != null)
          micCaptureSessionFactoryProvider.overrideWithValue(micFactory),
        if (captureDir != null)
          todayFiveCaptureDirProvider.overrideWithValue(captureDir),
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
}

void main() {
  testWidgets(
    'blind recall supports hint, peek, retry, remembered, and closed-vocab events',
    (tester) async {
      final analytics = _SpyAnalytics();
      const plan = TodayFivePlan(
        dateKey: 20261223,
        usedSampleFallback: false,
        items: [
          TodayFiveItem(
            id: 'craft:c1',
            slot: TodayFiveSlotKind.yesterday,
            text: 'Could we push it back an hour?',
            secondaryText: '能推迟一小时吗？',
            reusableChunk: 'push it back',
            blindRecallEligible: true,
            sourceKind: TodayFiveSourceKind.craftEntry,
          ),
          TodayFiveItem(
            id: 'vocab:v1',
            slot: TodayFiveSlotKind.fresh,
            text: 'Appreciate you stepping in.',
            secondaryText: '感谢你挺身而出。',
            blindRecallEligible: true,
            sourceKind: TodayFiveSourceKind.vocabularyContext,
          ),
        ],
      );

      await _pumpCard(tester, plan: plan, analytics: analytics);
      await tester.tap(find.byKey(const ValueKey<String>('today-five-cta')));
      await tester.pumpAndSettle();

      expect(find.text('能推迟一小时吗？'), findsOneWidget);
      expect(find.text('Could we push it back an hour?'), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('today-five-blind-mask')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('today-five-blind-hint')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Chunk: push it back'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('today-five-blind-peek')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Could we push it back an hour?'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('today-five-blind-retry')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Could we push it back an hour?'), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('today-five-blind-mask')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('today-five-blind-peek')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('today-five-blind-remembered')),
      );
      await tester.pumpAndSettle();

      expect(find.text('2 / 2'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey<String>('today-five-blind-hint')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Appreciate ___ _____ __.'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('today-five-listen-only')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Appreciate you stepping in.'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('today-five-blind-mask')),
        findsNothing,
      );

      final hintEvents = analytics.captures
          .where(
            (e) => e.name == AnalyticsEvents.todayFiveMinBlindRecallHintUsed,
          )
          .toList();
      expect(hintEvents, hasLength(2));
      expect(hintEvents.first.properties, {
        AnalyticsEvents.propSourceKind: AnalyticsEvents.sourceKindCraftEntry,
      });
      expect(hintEvents.last.properties, {
        AnalyticsEvents.propSourceKind:
            AnalyticsEvents.sourceKindVocabularyContext,
      });

      final revealedEvents = analytics.captures
          .where(
            (e) => e.name == AnalyticsEvents.todayFiveMinBlindRecallRevealed,
          )
          .toList();
      expect(revealedEvents, hasLength(2));
      expect(revealedEvents.first.properties, {
        AnalyticsEvents.propSourceKind: AnalyticsEvents.sourceKindCraftEntry,
        AnalyticsEvents.propMethod: AnalyticsEvents.revealMethodPeek,
        AnalyticsEvents.propUsedHint: true,
      });
      expect(revealedEvents.last.properties, {
        AnalyticsEvents.propSourceKind: AnalyticsEvents.sourceKindCraftEntry,
        AnalyticsEvents.propMethod: AnalyticsEvents.revealMethodPeek,
        AnalyticsEvents.propUsedHint: false,
      });

      final completedEvents = analytics.captures
          .where(
            (e) => e.name == AnalyticsEvents.todayFiveMinBlindRecallCompleted,
          )
          .toList();
      expect(completedEvents, hasLength(2));
      expect(completedEvents.first.properties, {
        AnalyticsEvents.propSourceKind: AnalyticsEvents.sourceKindCraftEntry,
        AnalyticsEvents.propOutcome: AnalyticsEvents.blindRecallOutcomeRetry,
        AnalyticsEvents.propUsedHint: true,
        AnalyticsEvents.propRecorded: false,
      });
      expect(completedEvents.last.properties, {
        AnalyticsEvents.propSourceKind: AnalyticsEvents.sourceKindCraftEntry,
        AnalyticsEvents.propOutcome:
            AnalyticsEvents.blindRecallOutcomeRemembered,
        AnalyticsEvents.propUsedHint: false,
        AnalyticsEvents.propRecorded: false,
      });

      for (final event in analytics.captures) {
        final serialized = '${event.properties}';
        expect(serialized, isNot(contains('Could we push')));
        expect(serialized, isNot(contains('push it back')));
        expect(serialized, isNot(contains('Appreciate')));
      }
    },
  );

  testWidgets('blind recall record reveals take and deletes temp wav on done', (
    tester,
  ) async {
    final tempDir = Directory.systemTemp.createTempSync('today_five_test_');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
    final analytics = _SpyAnalytics();
    const plan = TodayFivePlan(
      dateKey: 20261223,
      usedSampleFallback: false,
      items: [
        TodayFiveItem(
          id: 'craft:r1',
          slot: TodayFiveSlotKind.yesterday,
          text: 'Let me double check that.',
          secondaryText: '我再确认一下。',
          blindRecallEligible: true,
          sourceKind: TodayFiveSourceKind.craftEntry,
        ),
      ],
    );

    await _pumpCard(
      tester,
      plan: plan,
      analytics: analytics,
      micFactory: () =>
          MicCaptureSession(recorderFactory: _StubMicRecorder.new),
      captureDir: () async => tempDir,
    );
    await tester.tap(find.byKey(const ValueKey<String>('today-five-cta')));
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey<String>('today-five-blind-record')),
    );
    await tester.pump();
    for (
      var i = 0;
      i < 20 && find.text('Stop & reveal').evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    expect(find.text('Stop & reveal'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey<String>('today-five-blind-record')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Let me double check that.'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('today-five-blind-play-take')),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const ValueKey<String>('today-five-blind-remembered')),
    );
    await tester.pumpAndSettle();
    for (var i = 0; i < 20 && tempDir.listSync().isNotEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }

    final revealed = analytics.captures.singleWhere(
      (e) => e.name == AnalyticsEvents.todayFiveMinBlindRecallRevealed,
    );
    expect(revealed.properties, {
      AnalyticsEvents.propSourceKind: AnalyticsEvents.sourceKindCraftEntry,
      AnalyticsEvents.propMethod: AnalyticsEvents.revealMethodRecord,
      AnalyticsEvents.propUsedHint: false,
    });
    final completed = analytics.captures.singleWhere(
      (e) => e.name == AnalyticsEvents.todayFiveMinBlindRecallCompleted,
    );
    expect(completed.properties, {
      AnalyticsEvents.propSourceKind: AnalyticsEvents.sourceKindCraftEntry,
      AnalyticsEvents.propOutcome: AnalyticsEvents.blindRecallOutcomeRemembered,
      AnalyticsEvents.propUsedHint: false,
      AnalyticsEvents.propRecorded: true,
    });
    expect(tempDir.listSync(), isEmpty);
  });

  testWidgets('blind recall shows calm hint when mic permission is denied', (
    tester,
  ) async {
    final tempDir = Directory.systemTemp.createTempSync('today_five_denied_');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
    final analytics = _SpyAnalytics();
    const plan = TodayFivePlan(
      dateKey: 20261223,
      usedSampleFallback: false,
      items: [
        TodayFiveItem(
          id: 'craft:d1',
          slot: TodayFiveSlotKind.yesterday,
          text: 'Sounds like a plan.',
          secondaryText: '听起来不错。',
          blindRecallEligible: true,
          sourceKind: TodayFiveSourceKind.craftEntry,
        ),
      ],
    );

    await _pumpCard(
      tester,
      plan: plan,
      analytics: analytics,
      micFactory: () => MicCaptureSession(
        recorderFactory: () => _StubMicRecorder(grantPermission: false),
      ),
      captureDir: () async => tempDir,
    );
    await tester.tap(find.byKey(const ValueKey<String>('today-five-cta')));
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey<String>('today-five-blind-record')),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Microphone unavailable. Peek or switch to listen-only mode.'),
      findsOneWidget,
    );
    expect(find.text('Sounds like a plan.'), findsNothing);
  });
}
