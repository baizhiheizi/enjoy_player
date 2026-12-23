import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/core/analytics/analytics.dart';
import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/ai/application/ai_capability_providers.dart';
import 'package:enjoy_player/features/ai/domain/byok_not_configured_failure.dart';
import 'package:enjoy_player/features/ai/domain/capabilities/asr_capability.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_request.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_result.dart';
import 'package:enjoy_player/features/ai/domain/modality_kind.dart';
import 'package:enjoy_player/features/asr/application/asr_failure_analytics.dart';
import 'package:enjoy_player/features/asr/application/asr_generation_controller.dart';
import 'package:enjoy_player/features/asr/application/asr_generation_job.dart';
import 'package:enjoy_player/features/asr/data/asr_audio_extractor.dart';
import 'package:enjoy_player/features/transcript/application/transcript_repository_provider.dart';
import '../../../helpers/temp_dir_cleanup.dart';

void main() {
  late AppDatabase db;
  late TranscriptRepository repo;
  late Directory tempDir;

  setUp(() async {
    db = AppDatabase(executor: NativeDatabase.memory());
    repo = TranscriptRepository(db);
    tempDir = await Directory.systemTemp.createTemp('asr_controller_test_');
    final now = DateTime.utc(2026);
    await db.audioDao.insertRow(
      AudioRow(
        id: 'audio-1',
        aid: 'aid-1',
        provider: 'user',
        title: 'Audio',
        description: null,
        thumbnailUrl: null,
        durationSeconds: 10,
        language: 'es',
        translationKey: null,
        sourceText: null,
        voice: null,
        source: null,
        localUri: 'file://${tempDir.path}/audio.wav',
        md5: null,
        size: 3,
        mediaUrl: null,
        syncStatus: null,
        serverUpdatedAt: null,
        createdAt: now,
        updatedAt: now,
      ),
    );
  });

  tearDown(() async {
    await db.close();
    deleteTempDir(tempDir);
  });

  ProviderContainer containerFor(AsrCapability capability) {
    return ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        transcriptRepositoryProvider.overrideWithValue(repo),
        asrCapabilityProvider.overrideWithValue(capability),
      ],
    );
  }

  Future<String?> failingKeyFor(Object error) async {
    final source = File('${tempDir.path}/audio.wav')
      ..writeAsBytesSync([1, 2, 3]);
    final container = containerFor(_ThrowingAsrCapability(error));
    addTearDown(container.dispose);

    await container
        .read(asrGenerationControllerProvider('audio-1').notifier)
        .generateTranscript(mediaSourceUri: source.path, kind: MediaKind.audio);

    return container
        .read(asrGenerationControllerProvider('audio-1'))
        .valueOrNull
        ?.errorMessage;
  }

  test(
    'persists detected language and makes the generated track primary',
    () async {
      final source = File('${tempDir.path}/audio.wav')
        ..writeAsBytesSync([1, 2, 3]);
      final container = containerFor(
        const _ResultAsrCapability(
          AsrResult(
            text: 'Hello.',
            language: 'en',
            segments: [AsrSegment(start: 0, end: 1, text: 'Hello.')],
          ),
        ),
      );
      addTearDown(container.dispose);

      await container
          .read(asrGenerationControllerProvider('audio-1').notifier)
          .generateTranscript(
            mediaSourceUri: source.path,
            kind: MediaKind.audio,
          );

      final job = container
          .read(asrGenerationControllerProvider('audio-1'))
          .valueOrNull;
      final rows = await db.transcriptDao.listForTarget('Audio', 'audio-1');
      final session = await db.echoSessionDao.getLatestForTarget(
        'Audio',
        'audio-1',
      );
      expect(job?.phase, AsrGenerationPhase.success);
      expect(job?.language, 'en');
      expect(rows.single.language, 'en');
      expect(session?.transcriptId, rows.single.id);
      expect((await db.audioDao.getById('audio-1'))?.language, 'en-US');
    },
  );

  test('forwards media duration to the ASR request', () async {
    final source = File('${tempDir.path}/audio.wav')
      ..writeAsBytesSync([1, 2, 3]);
    final capability = _RecordingAsrCapability(
      const AsrResult(text: 'Hola.', language: 'es'),
    );
    final container = containerFor(capability);
    addTearDown(container.dispose);

    await container
        .read(asrGenerationControllerProvider('audio-1').notifier)
        .generateTranscript(mediaSourceUri: source.path, kind: MediaKind.audio);

    expect(capability.lastRequest, isNotNull);
    expect(capability.lastRequest!.durationSeconds, 10.0);
  });

  test(
    'maps an empty recognition result to no-speech without persistence',
    () async {
      final source = File('${tempDir.path}/audio.wav')
        ..writeAsBytesSync([1, 2, 3]);
      final container = containerFor(
        const _ResultAsrCapability(AsrResult(text: '')),
      );
      addTearDown(container.dispose);

      await container
          .read(asrGenerationControllerProvider('audio-1').notifier)
          .generateTranscript(
            mediaSourceUri: source.path,
            kind: MediaKind.audio,
          );

      final job = container
          .read(asrGenerationControllerProvider('audio-1'))
          .valueOrNull;
      expect(job?.phase, AsrGenerationPhase.error);
      expect(job?.errorMessage, 'asrErrorNoSpeech');
      expect(await db.transcriptDao.listForTarget('Audio', 'audio-1'), isEmpty);
    },
  );

  test('maps missing BYOK configuration to a friendly error', () async {
    final source = File('${tempDir.path}/audio.wav')
      ..writeAsBytesSync([1, 2, 3]);
    final container = containerFor(_ByokFailureAsrCapability());
    addTearDown(container.dispose);

    await container
        .read(asrGenerationControllerProvider('audio-1').notifier)
        .generateTranscript(mediaSourceUri: source.path, kind: MediaKind.audio);

    expect(
      container
          .read(asrGenerationControllerProvider('audio-1'))
          .valueOrNull
          ?.errorMessage,
      'asrErrorByokMissing',
    );
  });

  test('maps CreditsFailure to asrErrorCreditsExhausted', () async {
    final source = File('${tempDir.path}/audio.wav')
      ..writeAsBytesSync([1, 2, 3]);
    final container = containerFor(
      _ThrowingAsrCapability(const CreditsFailure('Daily limit reached')),
    );
    addTearDown(container.dispose);

    await container
        .read(asrGenerationControllerProvider('audio-1').notifier)
        .generateTranscript(mediaSourceUri: source.path, kind: MediaKind.audio);

    expect(
      container
          .read(asrGenerationControllerProvider('audio-1'))
          .valueOrNull
          ?.errorMessage,
      'asrErrorCreditsExhausted',
    );
  });

  test('carries the CreditsFailure on the job for the launcher CTA', () async {
    final source = File('${tempDir.path}/audio.wav')
      ..writeAsBytesSync([1, 2, 3]);
    const failure = CreditsFailure(
      'HTTP 402',
      requiredCredits: 1200,
      usedCredits: 400,
      limitCredits: 1000,
    );
    final container = containerFor(_ThrowingAsrCapability(failure));
    addTearDown(container.dispose);

    await container
        .read(asrGenerationControllerProvider('audio-1').notifier)
        .generateTranscript(mediaSourceUri: source.path, kind: MediaKind.audio);

    final job = container
        .read(asrGenerationControllerProvider('audio-1'))
        .valueOrNull;
    expect(job?.creditsFailure, same(failure));
    expect(job?.creditsFailure?.remainingCredits, 600);
  });

  test('maps NetworkFailure to asrErrorNetwork', () async {
    final source = File('${tempDir.path}/audio.wav')
      ..writeAsBytesSync([1, 2, 3]);
    final container = containerFor(
      _ThrowingAsrCapability(const NetworkFailure('timeout')),
    );
    addTearDown(container.dispose);

    await container
        .read(asrGenerationControllerProvider('audio-1').notifier)
        .generateTranscript(mediaSourceUri: source.path, kind: MediaKind.audio);

    expect(
      container
          .read(asrGenerationControllerProvider('audio-1'))
          .valueOrNull
          ?.errorMessage,
      'asrErrorNetwork',
    );
  });

  test('maps a rate-limited rejection to asrErrorRateLimited', () async {
    expect(
      await failingKeyFor(const NetworkFailure('HTTP 429', statusCode: 429)),
      'asrErrorRateLimited',
    );
  });

  test('maps a server-side rejection to asrErrorServiceUnavailable', () async {
    expect(
      await failingKeyFor(const NetworkFailure('HTTP 503', statusCode: 503)),
      'asrErrorServiceUnavailable',
    );
  });

  test('maps an oversized upload rejection to asrErrorFileTooLarge', () async {
    expect(
      await failingKeyFor(const NetworkFailure('HTTP 413', statusCode: 413)),
      'asrErrorFileTooLarge',
    );
  });

  test('maps an unclassified client rejection to asrErrorGeneric', () async {
    expect(
      await failingKeyFor(const NetworkFailure('HTTP 400', statusCode: 400)),
      'asrErrorGeneric',
    );
  });

  test('maps a revoked session to asrErrorSessionExpired', () async {
    expect(
      await failingKeyFor(
        const AuthFailure('HTTP 401', code: AuthFailureCode.sessionRevoked),
      ),
      'asrErrorSessionExpired',
    );
  });

  test('maps a BYOK provider 401 to asrErrorProviderAuth', () async {
    expect(
      await failingKeyFor(
        const AuthFailure(
          'ASR failed (401)',
          code: AuthFailureCode.invalidCredentials,
          byokProvider: true,
        ),
      ),
      'asrErrorProviderAuth',
    );
  });

  group('asrProviderFailureReason', () {
    test('reports a rejection without a status as network', () {
      expect(
        asrProviderFailureReason(const NetworkFailure('down')),
        AnalyticsFailureReason.network,
      );
    });

    test('reports rate limits and 5xx as server', () {
      for (final statusCode in [429, 500, 503]) {
        expect(
          asrProviderFailureReason(
            NetworkFailure('HTTP $statusCode', statusCode: statusCode),
          ),
          AnalyticsFailureReason.server,
          reason: 'status $statusCode',
        );
      }
    });

    test('reports an oversized upload as local', () {
      expect(
        asrProviderFailureReason(
          const NetworkFailure('HTTP 413', statusCode: 413),
        ),
        AnalyticsFailureReason.local,
      );
    });

    test('reports other client rejections as unknown', () {
      expect(
        asrProviderFailureReason(
          const NetworkFailure('HTTP 400', statusCode: 400),
        ),
        AnalyticsFailureReason.unknown,
      );
    });

    test('reports credits, provider billing, and session failures', () {
      expect(
        asrProviderFailureReason(const CreditsFailure('HTTP 402')),
        AnalyticsFailureReason.credits,
      );
      expect(
        asrProviderFailureReason(const ProviderBillingFailure('HTTP 402')),
        AnalyticsFailureReason.credits,
      );
      expect(
        asrProviderFailureReason(
          const AuthFailure('HTTP 401', code: AuthFailureCode.sessionRevoked),
        ),
        AnalyticsFailureReason.auth,
      );
    });

    test('reports a BYOK provider credential rejection as local', () {
      expect(
        asrProviderFailureReason(
          const AuthFailure(
            'ASR failed (401)',
            code: AuthFailureCode.invalidCredentials,
            byokProvider: true,
          ),
        ),
        AnalyticsFailureReason.local,
      );
    });

    test('reports timeouts distinctly and transport exceptions as network', () {
      expect(
        asrProviderFailureReason(TimeoutException('timed out')),
        AnalyticsFailureReason.timeout,
      );
      expect(
        asrProviderFailureReason(
          const NetworkFailure('HTTP 504', statusCode: 504),
        ),
        AnalyticsFailureReason.timeout,
      );
      expect(
        asrLongFormFailureReason('provider_timeout'),
        AnalyticsFailureReason.timeout,
      );
      expect(
        asrProviderFailureReason(const SocketException('connection refused')),
        AnalyticsFailureReason.network,
      );
    });
  });

  test('uses an explicit language when ASR does not detect one', () async {
    final source = File('${tempDir.path}/audio.wav')
      ..writeAsBytesSync([1, 2, 3]);
    final container = containerFor(
      const _ResultAsrCapability(AsrResult(text: 'Bonjour.')),
    );
    addTearDown(container.dispose);

    await container
        .read(asrGenerationControllerProvider('audio-1').notifier)
        .generateTranscript(
          mediaSourceUri: source.path,
          kind: MediaKind.audio,
          language: 'fr',
        );

    final rows = await db.transcriptDao.listForTarget('Audio', 'audio-1');
    expect(rows.single.language, 'fr');
    expect((await db.audioDao.getById('audio-1'))?.language, 'es');
  });

  test(
    'emits correlated task_id and timing on completion and failure',
    () async {
      final source = File('${tempDir.path}/audio.wav')
        ..writeAsBytesSync([1, 2, 3]);
      final analytics = _RecordingAnalytics();
      final successContainer = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          transcriptRepositoryProvider.overrideWithValue(repo),
          analyticsProvider.overrideWithValue(analytics),
          asrCapabilityProvider.overrideWithValue(
            const _ResultAsrCapability(
              AsrResult(
                text: 'Hello.',
                language: 'en',
                segments: [AsrSegment(start: 0, end: 1, text: 'Hello.')],
              ),
            ),
          ),
        ],
      );
      addTearDown(successContainer.dispose);

      await successContainer
          .read(asrGenerationControllerProvider('audio-1').notifier)
          .generateTranscript(
            mediaSourceUri: source.path,
            kind: MediaKind.audio,
          );

      expect(analytics.names, [
        AnalyticsEvents.transcriptGenerationRequested,
        AnalyticsEvents.transcriptGenerationCompleted,
      ]);
      final reqTaskId =
          analytics.captures[0].properties![AnalyticsEvents.propTaskId];
      final doneProps = analytics.captures[1].properties!;
      expect(reqTaskId, isA<String>());
      expect(doneProps[AnalyticsEvents.propTaskId], reqTaskId);
      expect(doneProps[AnalyticsEvents.propDurationMs], isA<int>());
      expect(doneProps[AnalyticsEvents.propFirstCueReadyMs], isA<int>());

      analytics.captures.clear();
      final timeoutContainer = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          transcriptRepositoryProvider.overrideWithValue(repo),
          analyticsProvider.overrideWithValue(analytics),
          asrCapabilityProvider.overrideWithValue(
            _ThrowingAsrCapability(TimeoutException('timed out')),
          ),
        ],
      );
      addTearDown(timeoutContainer.dispose);

      await timeoutContainer
          .read(asrGenerationControllerProvider('audio-1').notifier)
          .generateTranscript(
            mediaSourceUri: source.path,
            kind: MediaKind.audio,
          );

      expect(analytics.names, [
        AnalyticsEvents.transcriptGenerationRequested,
        AnalyticsEvents.transcriptGenerationFailed,
      ]);
      final failProps = analytics.captures[1].properties!;
      expect(
        failProps[AnalyticsEvents.propTaskId],
        analytics.captures[0].properties![AnalyticsEvents.propTaskId],
      );
      expect(
        failProps[AnalyticsEvents.propReason],
        AnalyticsFailureReason.timeout.name,
      );
      expect(failProps[AnalyticsEvents.propDurationMs], isA<int>());
    },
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

final class _ResultAsrCapability implements AsrCapability {
  const _ResultAsrCapability(this.result);

  final AsrResult result;

  @override
  Future<AsrResult> transcribe(AsrRequest request) async => result;
}

final class _RecordingAsrCapability implements AsrCapability {
  _RecordingAsrCapability(this.result);

  final AsrResult result;
  AsrRequest? lastRequest;

  @override
  Future<AsrResult> transcribe(AsrRequest request) async {
    lastRequest = request;
    return result;
  }
}

final class _ByokFailureAsrCapability implements AsrCapability {
  @override
  Future<AsrResult> transcribe(AsrRequest request) {
    throw const ByokNotConfiguredFailure(ModalityKind.asr);
  }
}

final class _ThrowingAsrCapability implements AsrCapability {
  _ThrowingAsrCapability(this.error);

  final Object error;

  @override
  Future<AsrResult> transcribe(AsrRequest request) {
    throw error;
  }
}
