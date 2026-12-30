import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/core/analytics/analytics.dart';
import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/files/file_storage.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/ai/application/ai_capability_providers.dart';
import 'package:enjoy_player/features/ai/domain/byok_not_configured_failure.dart';
import 'package:enjoy_player/features/ai/domain/capabilities/asr_capability.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_long_form_job_exception.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_long_form_models.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_long_form_phase.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_request.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_result.dart';
import 'package:enjoy_player/features/ai/domain/modality_kind.dart';
import 'package:enjoy_player/features/asr/application/asr_generation_job.dart';
import 'package:enjoy_player/features/asr/application/asr_generation_pipeline.dart';
import 'package:enjoy_player/features/asr/application/asr_task_tracker.dart';
import 'package:enjoy_player/features/asr/data/asr_audio_extractor.dart';
import 'package:enjoy_player/features/asr/data/asr_long_form_attempt_store.dart';
import 'package:enjoy_player/features/asr/domain/asr_audio_extraction_failure.dart';
import 'package:enjoy_player/features/library/application/library_repository_provider.dart';
import 'package:enjoy_player/features/library/data/library_repository.dart';
import 'package:enjoy_player/features/transcript/application/transcript_repository_provider.dart';

import '../../../helpers/temp_dir_cleanup.dart';

final class _SpyAnalytics implements Analytics {
  final List<({String name, Map<String, Object>? properties})> captures = [];

  @override
  void capture(String name, {Map<String, Object>? properties}) {
    captures.add((name: name, properties: properties));
  }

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

final class _StubAudioExtractor extends AsrAudioExtractor {
  _StubAudioExtractor({this.handler});

  final Future<AsrExtractedAudio> Function(
    String mediaSourceUri,
    MediaKind kind,
    void Function(double progress)? onProgress,
  )?
  handler;

  int callCount = 0;

  @override
  Future<AsrExtractedAudio> extractAudioFile({
    required String mediaSourceUri,
    required MediaKind kind,
    void Function(double progress)? onProgress,
    int maxBytes = 500 * 1024 * 1024,
  }) async {
    callCount++;
    final callback = handler;
    if (callback != null) {
      return callback(mediaSourceUri, kind, onProgress);
    }
    onProgress?.call(0.5);
    return AsrExtractedAudio(filePath: mediaSourceUri, byteLength: 128);
  }
}

final class _StubAsrCapability implements AsrCapability {
  _StubAsrCapability(this.handler);

  final Future<AsrResult> Function(AsrRequest request) handler;
  AsrRequest? lastRequest;

  @override
  Future<AsrResult> transcribe(AsrRequest request) {
    lastRequest = request;
    return handler(request);
  }
}

final class _StubTranscriptRepository extends TranscriptRepository {
  _StubTranscriptRepository(super.db, {this.onUpsert});

  final Future<String?> Function({
    required String mediaId,
    required String language,
    required List<TranscriptLine> lines,
  })?
  onUpsert;

  int upsertCalls = 0;
  String? lastLanguage;
  List<TranscriptLine>? lastLines;

  @override
  Future<String?> upsertAsrGeneratedTrack({
    required String mediaId,
    required String language,
    required List<TranscriptLine> lines,
    String? label,
    bool activateAsPrimary = true,
  }) async {
    upsertCalls++;
    lastLanguage = language;
    lastLines = lines;
    final callback = onUpsert;
    if (callback != null) {
      return callback(mediaId: mediaId, language: language, lines: lines);
    }
    return 'track-1';
  }
}

final class _StubMediaLibraryRepository extends MediaLibraryRepository {
  _StubMediaLibraryRepository(
    AppDatabase db, {
    this.errorToThrow,
    this.onUpdate,
  }) : super(db, FileStorage());

  final Object? errorToThrow;
  final void Function()? onUpdate;
  final List<({String mediaId, String language})> updates = [];

  @override
  Future<void> updateMediaLanguage(String id, String language) async {
    updates.add((mediaId: id, language: language));
    onUpdate?.call();
    final error = errorToThrow;
    if (error != null) throw error;
  }
}

typedef _ErrorRecord = ({
  String key,
  CreditsFailure? creditsFailure,
  AnalyticsFailureReason reason,
});

typedef _SuccessRecord = ({
  String language,
  String? detectedLanguage,
  String trackId,
});

final class _PipelineRunResult {
  final List<AsrGenerationPhase> phases = [];
  final List<double> progress = [];
  final List<_ErrorRecord> errors = [];
  int cancelledCount = 0;
  final List<_SuccessRecord> successes = [];
}

void main() {
  late AppDatabase db;
  late Directory tempDir;
  late String wavPath;

  setUp(() async {
    db = AppDatabase(executor: NativeDatabase.memory());
    tempDir = Directory.systemTemp.createTempSync('asr_pipeline_test_');
    final file = File('${tempDir.path}${Platform.pathSeparator}sample.wav')
      ..writeAsBytesSync(const [1, 2, 3, 4], flush: true);
    wavPath = file.path;

    final now = DateTime.utc(2026);
    await db.audioDao.insertRow(
      AudioRow(
        id: 'short-1',
        aid: 'aid-short',
        provider: 'user',
        title: 'Short',
        description: null,
        thumbnailUrl: null,
        durationSeconds: 12,
        language: 'es',
        translationKey: null,
        sourceText: null,
        voice: null,
        source: null,
        localUri: 'file://$wavPath',
        md5: null,
        size: 4,
        mediaUrl: null,
        syncStatus: null,
        serverUpdatedAt: null,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await db.audioDao.insertRow(
      AudioRow(
        id: 'long-1',
        aid: 'aid-long',
        provider: 'user',
        title: 'Long',
        description: null,
        thumbnailUrl: null,
        durationSeconds: 900,
        language: 'en',
        translationKey: null,
        sourceText: null,
        voice: null,
        source: null,
        localUri: 'file://$wavPath',
        md5: null,
        size: 4,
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

  Future<_PipelineRunResult> executePipeline({
    required String mediaId,
    required AsrCapability capability,
    _StubAudioExtractor? extractor,
    _StubTranscriptRepository? transcriptRepo,
    _StubMediaLibraryRepository? libraryRepo,
    Completer<void>? cancel,
    String? requestedLanguage,
    String fallbackLanguage = 'es',
    String? mediaSourceUri,
    bool useNullSource = false,
    MediaKind kind = MediaKind.audio,
    _SpyAnalytics? analytics,
  }) async {
    final result = _PipelineRunResult();
    final spy = analytics ?? _SpyAnalytics();
    final runner = Provider<Future<void> Function()>((ref) {
      final pipeline = AsrGenerationPipeline(
        ref: ref,
        mediaId: mediaId,
        onPhase: result.phases.add,
        onProgress: result.progress.add,
        onError: (key, {required task, creditsFailure, required reason}) {
          result.errors.add((
            key: key,
            creditsFailure: creditsFailure,
            reason: reason,
          ));
          task.failed(reason);
        },
        onCancelled: ({required task}) {
          result.cancelledCount++;
          task.failed(AnalyticsFailureReason.cancelled);
        },
        onSuccess:
            ({
              required language,
              required detectedLanguage,
              required startedAt,
              required trackId,
              required task,
            }) {
              result.successes.add((
                language: language,
                detectedLanguage: detectedLanguage,
                trackId: trackId,
              ));
              task.completed(firstCueReadyMs: 1);
            },
      );
      final task = AsrTaskTracker(
        analytics: spy,
        taskId: 'task-1',
        mediaKind: kind.name,
      );
      return () => pipeline.run(
        cancel: cancel ?? Completer<void>(),
        requestedLanguage: requestedLanguage,
        fallbackLanguage: fallbackLanguage,
        mediaSourceUri: useNullSource ? null : (mediaSourceUri ?? wavPath),
        kind: kind,
        task: task,
      );
    });

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        asrAudioExtractorProvider.overrideWithValue(
          extractor ?? _StubAudioExtractor(),
        ),
        asrCapabilityProvider.overrideWithValue(capability),
        transcriptRepositoryProvider.overrideWithValue(
          transcriptRepo ?? _StubTranscriptRepository(db),
        ),
        mediaLibraryRepositoryProvider.overrideWithValue(
          libraryRepo ?? _StubMediaLibraryRepository(db),
        ),
      ],
    );
    addTearDown(container.dispose);

    await container.read(runner)();
    return result;
  }

  test(
    'short-form happy path extracts, transcribes, persists, updates language, clears attempt, and succeeds',
    () async {
      final attemptStore = AsrLongFormAttemptStore(db);
      await attemptStore.save(
        AsrLongFormAttempt(
          mediaId: 'short-1',
          idempotencyKey: 'stale-key',
          declaredDurationSeconds: 12,
          startedAt: DateTime.utc(2026),
        ),
      );
      final libraryRepo = _StubMediaLibraryRepository(db);
      final transcriptRepo = _StubTranscriptRepository(db);
      final extractor = _StubAudioExtractor();

      final result = await executePipeline(
        mediaId: 'short-1',
        extractor: extractor,
        transcriptRepo: transcriptRepo,
        libraryRepo: libraryRepo,
        capability: _StubAsrCapability(
          (_) async => const AsrResult(
            text: 'Hello there.',
            language: 'en',
            segments: [AsrSegment(start: 0, end: 1.5, text: 'Hello there.')],
          ),
        ),
      );

      expect(extractor.callCount, 1);
      expect(result.phases, [
        AsrGenerationPhase.extracting,
        AsrGenerationPhase.recognizing,
        AsrGenerationPhase.persisting,
      ]);
      expect(result.progress, [0.5]);
      expect(transcriptRepo.upsertCalls, 1);
      expect(transcriptRepo.lastLanguage, 'en');
      expect(libraryRepo.updates, [(mediaId: 'short-1', language: 'en')]);
      expect(await attemptStore.load('short-1'), isNull);
      expect(result.errors, isEmpty);
      expect(result.cancelledCount, 0);
      expect(result.successes, [
        (language: 'en', detectedLanguage: 'en', trackId: 'track-1'),
      ]);
    },
  );

  test('long-form resume with persisted jobId skips extraction', () async {
    await AsrLongFormAttemptStore(db).save(
      AsrLongFormAttempt(
        mediaId: 'long-1',
        idempotencyKey: 'idem-1',
        declaredDurationSeconds: 900,
        startedAt: DateTime.utc(2026),
        jobId: 'job-42',
        mediaReference: 'ref-42',
      ),
    );
    final extractor = _StubAudioExtractor();
    final capability = _StubAsrCapability((request) async {
      request.onLongFormPhase?.call(AsrLongFormClientPhase.polling);
      return const AsrResult(
        text: 'Resumed line.',
        language: 'en',
        segments: [AsrSegment(start: 0, end: 2, text: 'Resumed line.')],
      );
    });

    final result = await executePipeline(
      mediaId: 'long-1',
      extractor: extractor,
      capability: capability,
      fallbackLanguage: 'en',
    );

    expect(extractor.callCount, 0);
    expect(capability.lastRequest?.existingJobId, 'job-42');
    expect(capability.lastRequest?.existingMediaReference, 'ref-42');
    expect(capability.lastRequest?.idempotencyKey, 'idem-1');
    expect(capability.lastRequest?.audioPath, isNull);
    expect(result.phases, [
      AsrGenerationPhase.polling,
      AsrGenerationPhase.persisting,
    ]);
    expect(result.successes, hasLength(1));
    expect(await AsrLongFormAttemptStore(db).load('long-1'), isNull);
  });

  test('cancellation before transcribe skips ASR and clears attempt', () async {
    final cancel = Completer<void>();
    await AsrLongFormAttemptStore(db).save(
      AsrLongFormAttempt(
        mediaId: 'long-1',
        idempotencyKey: 'idem-cancel',
        declaredDurationSeconds: 900,
        startedAt: DateTime.utc(2026),
      ),
    );
    var transcribeCalled = false;
    final extractor = _StubAudioExtractor(
      handler: (uri, _, onProgress) async {
        onProgress?.call(0.3);
        cancel.complete();
        onProgress?.call(0.8);
        return AsrExtractedAudio(filePath: uri, byteLength: 64);
      },
    );

    final result = await executePipeline(
      mediaId: 'long-1',
      cancel: cancel,
      extractor: extractor,
      capability: _StubAsrCapability((_) async {
        transcribeCalled = true;
        return const AsrResult(text: 'Should not run');
      }),
    );

    expect(transcribeCalled, isFalse);
    expect(result.progress, [0.3]);
    expect(result.cancelledCount, 1);
    expect(result.errors, isEmpty);
    expect(result.successes, isEmpty);
    expect(await AsrLongFormAttemptStore(db).load('long-1'), isNull);
  });

  test('cancellation during transcribe aborts before persist', () async {
    final cancel = Completer<void>();
    final transcriptRepo = _StubTranscriptRepository(db);

    final result = await executePipeline(
      mediaId: 'short-1',
      cancel: cancel,
      transcriptRepo: transcriptRepo,
      capability: _StubAsrCapability((_) async {
        cancel.complete();
        return const AsrResult(
          text: 'Late result.',
          segments: [AsrSegment(start: 0, end: 1, text: 'Late result.')],
        );
      }),
    );

    expect(transcriptRepo.upsertCalls, 0);
    expect(result.cancelledCount, 1);
    expect(result.successes, isEmpty);
  });

  test(
    'cancellation after upsert clears attempt and returns cancelled',
    () async {
      final cancel = Completer<void>();
      final transcriptRepo = _StubTranscriptRepository(
        db,
        onUpsert:
            ({required mediaId, required language, required lines}) async {
              cancel.complete();
              return 'track-99';
            },
      );

      final result = await executePipeline(
        mediaId: 'short-1',
        cancel: cancel,
        transcriptRepo: transcriptRepo,
        capability: _StubAsrCapability(
          (_) async => const AsrResult(
            text: 'Persist then cancel.',
            language: 'en',
            segments: [
              AsrSegment(start: 0, end: 1, text: 'Persist then cancel.'),
            ],
          ),
        ),
      );

      expect(transcriptRepo.upsertCalls, 1);
      expect(result.cancelledCount, 1);
      expect(result.successes, isEmpty);
      expect(await AsrLongFormAttemptStore(db).load('short-1'), isNull);
    },
  );

  test(
    'cancellation after persist inside language update returns cancelled',
    () async {
      final cancel = Completer<void>();
      final libraryRepo = _StubMediaLibraryRepository(
        db,
        onUpdate: cancel.complete,
      );
      final result = await executePipeline(
        mediaId: 'short-1',
        cancel: cancel,
        libraryRepo: libraryRepo,
        capability: _StubAsrCapability(
          (_) async => const AsrResult(text: 'Done.', language: 'fr'),
        ),
      );

      expect(result.cancelledCount, 1);
      expect(result.successes, isEmpty);
      expect(libraryRepo.updates, [(mediaId: 'short-1', language: 'fr')]);
    },
  );

  test(
    'null and empty mediaSourceUri report asrErrorUnsupportedSource',
    () async {
      for (final (useNull, uri) in [(true, null), (false, '')]) {
        final result = await executePipeline(
          mediaId: 'short-1',
          useNullSource: useNull,
          mediaSourceUri: uri,
          capability: _StubAsrCapability(
            (_) async => const AsrResult(text: 'unused'),
          ),
        );

        expect(result.errors, [
          (
            key: 'asrErrorUnsupportedSource',
            creditsFailure: null,
            reason: AnalyticsFailureReason.local,
          ),
        ]);
      }
    },
  );

  test('zero-byte extraction reports asrErrorGeneric and cleans up', () async {
    final tempExtracted = File(
      '${tempDir.path}${Platform.pathSeparator}empty_extract.wav',
    )..writeAsBytesSync(const []);
    final extractor = _StubAudioExtractor(
      handler: (_, _, _) async => AsrExtractedAudio(
        filePath: tempExtracted.path,
        byteLength: 0,
        deleteAfterUse: true,
      ),
    );

    final result = await executePipeline(
      mediaId: 'short-1',
      extractor: extractor,
      capability: _StubAsrCapability(
        (_) async => const AsrResult(text: 'unused'),
      ),
    );

    expect(result.errors, [
      (
        key: 'asrErrorGeneric',
        creditsFailure: null,
        reason: AnalyticsFailureReason.local,
      ),
    ]);
    expect(tempExtracted.existsSync(), isFalse);
  });

  test('AsrAudioExtractionException maps to extraction message key', () async {
    final extractor = _StubAudioExtractor(
      handler: (_, _, _) async => throw AsrAudioExtractionException(
        AsrAudioExtractionFailureReason.noAudioTrack,
        'no audio',
      ),
    );

    final result = await executePipeline(
      mediaId: 'short-1',
      extractor: extractor,
      capability: _StubAsrCapability(
        (_) async => const AsrResult(text: 'unused'),
      ),
    );

    expect(result.errors, [
      (
        key: 'asrErrorNoAudioTrack',
        creditsFailure: null,
        reason: AnalyticsFailureReason.local,
      ),
    ]);
  });

  test('ByokNotConfiguredFailure maps to asrErrorByokMissing', () async {
    final result = await executePipeline(
      mediaId: 'short-1',
      capability: _StubAsrCapability(
        (_) async => throw const ByokNotConfiguredFailure(ModalityKind.asr),
      ),
    );

    expect(result.errors, [
      (
        key: 'asrErrorByokMissing',
        creditsFailure: null,
        reason: AnalyticsFailureReason.auth,
      ),
    ]);
  });

  test(
    'AsrLongFormJobException handles cancelled, credits, and generic cases',
    () async {
      final cancelled = await executePipeline(
        mediaId: 'long-1',
        capability: _StubAsrCapability(
          (_) async => throw const AsrLongFormJobException(
            category: 'cancelled',
            retryable: false,
          ),
        ),
      );
      expect(cancelled.cancelledCount, 1);
      expect(cancelled.errors, isEmpty);

      await AsrLongFormAttemptStore(db).save(
        AsrLongFormAttempt(
          mediaId: 'long-1',
          idempotencyKey: 'idem-credits',
          declaredDurationSeconds: 900,
          startedAt: DateTime.utc(2026),
        ),
      );
      final credits = await executePipeline(
        mediaId: 'long-1',
        capability: _StubAsrCapability(
          (_) async => throw const AsrLongFormJobException(
            category: 'credits_exhausted',
            retryable: false,
          ),
        ),
      );
      expect(credits.errors, hasLength(1));
      expect(credits.errors.single.key, 'asrErrorCreditsExhausted');
      expect(credits.errors.single.creditsFailure, isA<CreditsFailure>());
      expect(credits.errors.single.reason, AnalyticsFailureReason.credits);
      expect(await AsrLongFormAttemptStore(db).load('long-1'), isNull);

      final generic = await executePipeline(
        mediaId: 'long-1',
        capability: _StubAsrCapability(
          (_) async => throw const AsrLongFormJobException(
            category: 'provider_failure',
            retryable: false,
          ),
        ),
      );
      expect(generic.errors, [
        (
          key: 'asrErrorGeneric',
          creditsFailure: null,
          reason: AnalyticsFailureReason.server,
        ),
      ]);
    },
  );

  test('generic provider error maps key and failure reason', () async {
    final result = await executePipeline(
      mediaId: 'short-1',
      capability: _StubAsrCapability(
        (_) async => throw StateError('unexpected'),
      ),
    );

    expect(result.errors, [
      (
        key: 'asrErrorGeneric',
        creditsFailure: null,
        reason: AnalyticsFailureReason.unknown,
      ),
    ]);
  });

  test(
    'empty speech lines clear attempt and report asrErrorNoSpeech',
    () async {
      await AsrLongFormAttemptStore(db).save(
        AsrLongFormAttempt(
          mediaId: 'long-1',
          idempotencyKey: 'idem-empty',
          declaredDurationSeconds: 900,
          startedAt: DateTime.utc(2026),
        ),
      );

      final result = await executePipeline(
        mediaId: 'long-1',
        capability: _StubAsrCapability(
          (_) async => const AsrResult(text: '   '),
        ),
      );

      expect(result.errors, [
        (
          key: 'asrErrorNoSpeech',
          creditsFailure: null,
          reason: AnalyticsFailureReason.local,
        ),
      ]);
      expect(await AsrLongFormAttemptStore(db).load('long-1'), isNull);
    },
  );

  test(
    'upsertAsrGeneratedTrack returning null reports asrErrorGeneric',
    () async {
      final result = await executePipeline(
        mediaId: 'short-1',
        transcriptRepo: _StubTranscriptRepository(
          db,
          onUpsert:
              ({required mediaId, required language, required lines}) async =>
                  null,
        ),
        capability: _StubAsrCapability(
          (_) async => const AsrResult(text: 'Hello.'),
        ),
      );

      expect(result.errors, [
        (
          key: 'asrErrorGeneric',
          creditsFailure: null,
          reason: AnalyticsFailureReason.local,
        ),
      ]);
      expect(result.successes, isEmpty);
    },
  );

  test(
    'swallows FileFailure during updateMediaLanguage and still succeeds',
    () async {
      final libraryRepo = _StubMediaLibraryRepository(
        db,
        errorToThrow: const FileFailure('read-only'),
      );

      final result = await executePipeline(
        mediaId: 'short-1',
        libraryRepo: libraryRepo,
        capability: _StubAsrCapability(
          (_) async => const AsrResult(text: 'Hola.', language: 'es'),
        ),
      );

      expect(libraryRepo.updates, [(mediaId: 'short-1', language: 'es')]);
      expect(result.errors, isEmpty);
      expect(result.successes, [
        (language: 'es', detectedLanguage: 'es', trackId: 'track-1'),
      ]);
    },
  );

  test('outer catch handles unexpected exception and reports error', () async {
    final result = await executePipeline(
      mediaId: 'short-1',
      transcriptRepo: _StubTranscriptRepository(
        db,
        onUpsert:
            ({required mediaId, required language, required lines}) async =>
                throw const NetworkFailure('offline'),
      ),
      capability: _StubAsrCapability(
        (_) async => const AsrResult(text: 'Hello.'),
      ),
    );

    expect(result.errors, [
      (
        key: 'asrErrorNetwork',
        creditsFailure: null,
        reason: AnalyticsFailureReason.network,
      ),
    ]);
    expect(result.successes, isEmpty);
  });
}
