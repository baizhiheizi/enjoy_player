library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/core/analytics/analytics_events.dart';

void main() {
  group('event names', () {
    test('are snake_case object_verb strings, unique', () {
      const names = AnalyticsEvents.all;
      expect(names, isNotEmpty);
      expect(names.toSet(), hasLength(names.length));
      final pattern = RegExp(r'^[a-z]+(_[a-z]+)+$');
      for (final name in names) {
        expect(pattern.hasMatch(name), isTrue, reason: name);
      }
    });
  });

  group('property builders', () {
    test('emit only allowlisted property keys', () {
      final allowlist = AnalyticsEvents.propertyKeys.toSet();
      final samples = <Map<String, Object>>[
        AnalyticsEvents.practiceStarted(
          surface: 'shadow_reading',
          itemCount: 1,
        ),
        AnalyticsEvents.practiceCompleted(
          surface: 'flashcard',
          durationSeconds: 10,
          itemsCompleted: 1,
        ),
        AnalyticsEvents.transcriptRequested(
          source: 'asr',
          mediaKind: 'video',
          taskId: '00000000-0000-4000-8000-000000000001',
        ),
        AnalyticsEvents.transcriptRequested(source: 'cloud_fetch'),
        AnalyticsEvents.transcriptCompleted(
          source: 'subtitle_import',
          durationSeconds: 1,
          taskId: '00000000-0000-4000-8000-000000000001',
          durationMs: 1200,
          firstCueReadyMs: 1150,
        ),
        AnalyticsEvents.transcriptFailed(
          source: 'asr',
          reason: AnalyticsFailureReason.timeout,
          taskId: '00000000-0000-4000-8000-000000000001',
          durationMs: 30000,
        ),
        AnalyticsEvents.lookupPerformed(source: 'selection', cacheHit: false),
        AnalyticsEvents.translationRequestedProps(
          kind: 'contextual',
          cacheHit: true,
        ),
        AnalyticsEvents.craftCreated(mode: 'capture'),
        AnalyticsEvents.craftCompleted(durationSeconds: 30),
        AnalyticsEvents.vocabularyReview(reviewedCount: 5, correctCount: 4),
        AnalyticsEvents.purchaseStarted(tier: 'pro'),
        AnalyticsEvents.purchaseCompleted(tier: 'pro'),
        AnalyticsEvents.creditsPurchased(packageId: 'pkg-1'),
        AnalyticsEvents.onboardingEntry(
          entryPath: AnalyticsEvents.entryPathSample,
        ),
        AnalyticsEvents.todayFiveMinExposedProps(itemCount: 5),
        AnalyticsEvents.todayFiveMinStartedProps(
          itemCount: 5,
          mode: AnalyticsEvents.modeSpeaking,
        ),
        AnalyticsEvents.todayFiveMinCompletedProps(
          durationSeconds: 240,
          itemsCompleted: 5,
          mode: AnalyticsEvents.modeListenOnly,
        ),
        AnalyticsEvents.todayFiveMinBlindRecallHintUsedProps(
          sourceKind: AnalyticsEvents.sourceKindCraftEntry,
        ),
        AnalyticsEvents.todayFiveMinBlindRecallRevealedProps(
          sourceKind: AnalyticsEvents.sourceKindVocabularyContext,
          method: AnalyticsEvents.revealMethodPeek,
          usedHint: true,
        ),
        AnalyticsEvents.todayFiveMinBlindRecallCompletedProps(
          sourceKind: AnalyticsEvents.sourceKindCraftEntry,
          outcome: AnalyticsEvents.blindRecallOutcomeRemembered,
          usedHint: false,
          recorded: true,
        ),
      ];
      for (final properties in samples) {
        for (final key in properties.keys) {
          expect(allowlist.contains(key), isTrue, reason: key);
        }
      }
    });

    test('failure reasons are a closed enum; names are the payload', () {
      expect(AnalyticsFailureReason.values.map((r) => r.name).toSet(), {
        'network',
        'credits',
        'auth',
        'server',
        'local',
        'cancelled',
        'timeout',
        'unknown',
      });
    });

    test('newTaskId returns unique UUID v4 identifiers', () {
      final uuidV4 = RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      );
      final first = AnalyticsEvents.newTaskId();
      final second = AnalyticsEvents.newTaskId();
      expect(uuidV4.hasMatch(first), isTrue, reason: first);
      expect(uuidV4.hasMatch(second), isTrue, reason: second);
      expect(first, isNot(equals(second)));
    });
  });

  group('catalog doc sync', () {
    test('keeps events, properties, and failure reasons in sync with docs', () {
      final doc = File('docs/features/analytics.md').readAsStringSync();
      for (final event in AnalyticsEvents.all) {
        expect(
          doc.contains('`$event`'),
          isTrue,
          reason: 'missing event $event',
        );
      }
      for (final key in AnalyticsEvents.propertyKeys) {
        expect(doc.contains('`$key`'), isTrue, reason: 'missing key $key');
      }
      for (final reason in AnalyticsFailureReason.values) {
        expect(
          doc.contains('`${reason.name}`'),
          isTrue,
          reason: 'missing reason ${reason.name}',
        );
      }
    });
  });
}
