import 'dart:async';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/analytics/analytics.dart';
import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_fetch_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_repository_provider.dart';
import 'package:enjoy_player/features/transcript/domain/transcript_fetch_status.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final class _PrefsCtrl extends AppPreferencesCtrl {
  @override
  Future<AppPreferencesState> build() async => const AppPreferencesState(
    locale: kAppDefaultDisplayLocale,
    learningLanguage: 'en-US',
    nativeLanguage: 'zh-CN',
  );
}

final class _RecordingAnalytics implements Analytics {
  final List<({String name, Map<String, Object>? properties})> captures = [];

  List<String> get names => captures.map((c) => c.name).toList();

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

final class _StubRepo extends TranscriptRepository {
  _StubRepo(super.db, this._handler);

  final Future<TranscriptResolveResult> Function() _handler;

  @override
  Future<TranscriptResolveResult> resolveOnOpen(
    String mediaId, {
    bool forceCloud = false,
    bool fetchCloud = true,
    bool bypassCache = false,
    bool preferVideoLanguagePrimary = false,
    String? nativeLanguage,
    String? learningLanguage,
  }) => _handler();
}

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'emits correlated cloud_fetch task_id and first_cue_ready_ms on success',
    () async {
      final analytics = _RecordingAnalytics();
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          analyticsProvider.overrideWithValue(analytics),
          appPreferencesCtrlProvider.overrideWith(_PrefsCtrl.new),
          transcriptRepositoryProvider.overrideWithValue(
            _StubRepo(
              db,
              () async => const TranscriptResolveResult(
                hasTracks: true,
                cloud: TranscriptCloudFetchResult(
                  status: TranscriptCloudFetchStatus.success,
                ),
              ),
            ),
          ),
        ],
      );

      await container
          .read(transcriptFetchCtrlProvider('m-1').notifier)
          .refreshFromCloud(signedIn: true);
      await pumpEventQueue();
      container.dispose();

      expect(analytics.names, [
        AnalyticsEvents.transcriptGenerationRequested,
        AnalyticsEvents.transcriptGenerationCompleted,
      ]);
      final req = analytics.captures[0].properties!;
      final done = analytics.captures[1].properties!;
      expect(req[AnalyticsEvents.propSource], AnalyticsEvents.sourceCloudFetch);
      expect(done[AnalyticsEvents.propTaskId], req[AnalyticsEvents.propTaskId]);
      expect(done[AnalyticsEvents.propDurationMs], isA<int>());
      expect(done[AnalyticsEvents.propFirstCueReadyMs], isA<int>());
    },
  );

  test(
    'emits failed event when resolveOnOpen returns error uiStatus',
    () async {
      final analytics = _RecordingAnalytics();
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          analyticsProvider.overrideWithValue(analytics),
          appPreferencesCtrlProvider.overrideWith(_PrefsCtrl.new),
          transcriptRepositoryProvider.overrideWithValue(
            _StubRepo(
              db,
              () async => const TranscriptResolveResult(
                hasTracks: false,
                cloud: TranscriptCloudFetchResult(
                  status: TranscriptCloudFetchStatus.error,
                  errorMessage: 'upstream failed',
                ),
              ),
            ),
          ),
        ],
      );

      await container
          .read(transcriptFetchCtrlProvider('m-2').notifier)
          .refreshFromCloud(signedIn: true);
      await pumpEventQueue();
      container.dispose();

      expect(analytics.names, [
        AnalyticsEvents.transcriptGenerationRequested,
        AnalyticsEvents.transcriptGenerationFailed,
      ]);
      expect(
        analytics.captures[1].properties![AnalyticsEvents.propReason],
        AnalyticsFailureReason.server.name,
      );
    },
  );

  test('propagates typed failureReason from TranscriptResolveResult', () async {
    for (final reason in const [
      AnalyticsFailureReason.timeout,
      AnalyticsFailureReason.network,
      AnalyticsFailureReason.credits,
    ]) {
      final analytics = _RecordingAnalytics();
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          analyticsProvider.overrideWithValue(analytics),
          appPreferencesCtrlProvider.overrideWith(_PrefsCtrl.new),
          transcriptRepositoryProvider.overrideWithValue(
            _StubRepo(
              db,
              () async => TranscriptResolveResult(
                hasTracks: false,
                cloud: TranscriptCloudFetchResult(
                  status: TranscriptCloudFetchStatus.error,
                  errorMessage: 'failed',
                  failureReason: reason,
                ),
                failureReason: reason,
              ),
            ),
          ),
        ],
      );

      await container
          .read(transcriptFetchCtrlProvider('m-${reason.name}').notifier)
          .refreshFromCloud(signedIn: true);
      await pumpEventQueue();
      container.dispose();

      expect(
        analytics.captures.last.properties![AnalyticsEvents.propReason],
        reason.name,
      );
    }
  });

  test('still emits terminal event if container disposes mid-flight', () async {
    final gate = Completer<TranscriptResolveResult>();
    final analytics = _RecordingAnalytics();
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        analyticsProvider.overrideWithValue(analytics),
        appPreferencesCtrlProvider.overrideWith(_PrefsCtrl.new),
        transcriptRepositoryProvider.overrideWithValue(
          _StubRepo(db, () => gate.future),
        ),
      ],
    );

    final future = container
        .read(transcriptFetchCtrlProvider('m-3').notifier)
        .refreshFromCloud(signedIn: true);
    await pumpEventQueue();
    container.dispose();
    gate.complete(
      const TranscriptResolveResult(
        hasTracks: true,
        cloud: TranscriptCloudFetchResult(
          status: TranscriptCloudFetchStatus.success,
        ),
      ),
    );
    await future;

    expect(analytics.names, [
      AnalyticsEvents.transcriptGenerationRequested,
      AnalyticsEvents.transcriptGenerationCompleted,
    ]);
  });
}
