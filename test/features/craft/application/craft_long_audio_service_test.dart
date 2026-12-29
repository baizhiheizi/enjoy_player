import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/api_exception.dart';
import 'package:enjoy_player/data/api/services/ai/asr_api.dart';
import 'package:enjoy_player/data/api/services/ai/asr_media_upload_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_long_form_models.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/application/craft_long_audio_service.dart';
import 'package:enjoy_player/features/craft/application/craft_session_env.dart';
import 'package:enjoy_player/features/craft/domain/craft_draft.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';

import '../../../helpers/temp_dir_cleanup.dart';

final _dummyClient = ApiClient(
  httpClient: http.Client(),
  getBaseUrl: () async => 'https://enjoy.test',
  getAccessToken: () async => 'tok',
);

final class _Env implements CraftSessionEnv {
  _Env(this.db);

  final AppDatabase db;
  String? userId = 'u1';
  bool mounted = true;
  int epoch = 0;
  CraftEntriesState state = const CraftEntriesState();

  @override
  int get accountEpoch => epoch;

  @override
  bool get isMounted => mounted;

  @override
  String? get currentUserId => userId;

  @override
  AppDatabase readDatabase() => db;

  @override
  void patchState(CraftEntriesState Function(CraftEntriesState current) patch) {
    state = patch(state);
  }

  @override
  Future<void> enqueueSync(
    SyncEntityType type,
    String id,
    SyncAction action,
  ) async {}
}

final class _FakeUploadApi extends AsrMediaUploadApi {
  _FakeUploadApi() : super(_dummyClient);

  final refs = <String>[];
  int failRemaining = 0;

  @override
  Future<({String mediaReference, int byteLength})> upload({
    required String mediaReference,
    List<int>? bytes,
    String? filePath,
    String contentType = 'audio/wav',
  }) async {
    refs.add(mediaReference);
    if (failRemaining > 0) {
      failRemaining--;
      throw const ApiException(message: 'upload failed', statusCode: 500);
    }
    return (mediaReference: mediaReference, byteLength: 1024);
  }
}

final class _FakeAsrApi extends AsrApi {
  _FakeAsrApi() : super(_dummyClient);

  final submitKeys = <String>[];
  final submitSources = <String?>[];
  final submitDurations = <double>[];
  final submitResults = <Future<AsrLongFormJob> Function()>[];
  final pollResults = <Future<AsrLongFormJob> Function(String jobId)>[];
  int pollCalls = 0;

  @override
  Future<AsrLongFormJob> submitLongForm({
    required String mediaReference,
    required double durationSeconds,
    required String idempotencyKey,
    String? language,
    String? source,
  }) {
    submitKeys.add(idempotencyKey);
    submitSources.add(source);
    submitDurations.add(durationSeconds);
    if (submitResults.isNotEmpty) {
      return submitResults.removeAt(0)();
    }
    return Future.value(
      const AsrLongFormJob(
        jobId: 'job-1',
        status: AsrLongFormJobStatus.accepted,
      ),
    );
  }

  @override
  Future<AsrLongFormJob> getTranscriptionJob(String jobId) {
    pollCalls++;
    if (pollResults.isNotEmpty) {
      return pollResults.removeAt(0)(jobId);
    }
    return Future.value(
      const AsrLongFormJob(
        jobId: 'job-1',
        status: AsrLongFormJobStatus.completed,
        transcript: AsrLongFormTranscript(
          text: 'Hello from a long recording.',
          language: 'en-US',
          actualDurationSeconds: 245,
        ),
      ),
    );
  }
}

void main() {
  test(
    'uploads with craft source, retries transient poll, and cleans up file',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final dir = await Directory.systemTemp.createTemp('craft_long_audio_');
      addTearDown(() => deleteTempDir(dir));
      final file = File(p.join(dir.path, 'take.wav'))
        ..writeAsBytesSync(List<int>.filled(1024, 1));

      final env = _Env(db);
      final uploadApi = _FakeUploadApi();
      final asrApi = _FakeAsrApi()
        ..pollResults.addAll([
          (_) async => const AsrLongFormJob(
            jobId: 'job-1',
            status: AsrLongFormJobStatus.processing,
          ),
          (_) async => throw const ApiException(message: 'gw', statusCode: 502),
          (_) async => const AsrLongFormJob(
            jobId: 'job-1',
            status: AsrLongFormJobStatus.completed,
            transcript: AsrLongFormTranscript(
              text: 'Long dictated note.',
              language: 'en',
              actualDurationSeconds: 240,
            ),
          ),
        ]);
      final delays = <Duration>[];
      final service = CraftLongAudioService(
        env: env,
        readAsrApi: () => asrApi,
        readUploadApi: () => uploadApi,
        sleep: (d) async => delays.add(d),
      );
      addTearDown(service.dispose);

      String? receivedText;
      final retained = await service.run(
        (
          path: file.path,
          originatingUserId: 'u1',
          durationMs: 240000,
          byteLength: 1024,
          limitReached: false,
        ),
        onTranscribed:
            ({
              required text,
              required detectedLanguage,
              required durationMs,
              required limitReached,
              required ownerId,
            }) async {
              receivedText = text;
              return true;
            },
      );

      expect(retained, isFalse);
      expect(receivedText, 'Long dictated note.');
      expect(uploadApi.refs, hasLength(1));
      expect(asrApi.submitSources, ['craft']);
      expect(asrApi.submitDurations, [240]);
      expect(asrApi.pollCalls, 3);
      expect(delays, hasLength(3));
      expect(env.state.longAudioPhase, isNull);
      expect(env.state.hasPendingLongAudio, isFalse);
      expect(await file.exists(), isFalse);
    },
  );

  test(
    'retry reuses completed upload, jobId, and cached transcript without double-uploading',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final dir = await Directory.systemTemp.createTemp('craft_long_retry_');
      addTearDown(() => deleteTempDir(dir));
      final file = File(p.join(dir.path, 'take.wav'))
        ..writeAsBytesSync(List<int>.filled(1024, 2));

      final env = _Env(db);
      final uploadApi = _FakeUploadApi();
      final asrApi = _FakeAsrApi()
        ..submitResults.addAll([
          () async => throw const SocketException('offline'),
          () async => const AsrLongFormJob(
            jobId: 'job-retry',
            status: AsrLongFormJobStatus.accepted,
          ),
        ]);
      final service = CraftLongAudioService(
        env: env,
        readAsrApi: () => asrApi,
        readUploadApi: () => uploadApi,
        sleep: (_) async {},
      );
      addTearDown(service.dispose);

      final kept = await service.run(
        (
          path: file.path,
          originatingUserId: 'u1',
          durationMs: 200000,
          byteLength: 1024,
          limitReached: false,
        ),
        onTranscribed:
            ({
              required text,
              required detectedLanguage,
              required durationMs,
              required limitReached,
              required ownerId,
            }) async => false,
      );

      expect(kept, isTrue);
      expect(env.state.failure, isA<CraftOfflineFailure>());
      expect(uploadApi.refs, hasLength(1));
      expect(await file.exists(), isTrue);

      await service.retry(
        onTranscribed:
            ({
              required text,
              required detectedLanguage,
              required durationMs,
              required limitReached,
              required ownerId,
            }) async => false,
      );
      expect(uploadApi.refs, hasLength(1));
      expect(asrApi.submitKeys, hasLength(2));
      expect(asrApi.submitKeys[0], asrApi.submitKeys[1]);
      expect(service.hasPending, isTrue);

      var handledCount = 0;
      await service.retry(
        onTranscribed:
            ({
              required text,
              required detectedLanguage,
              required durationMs,
              required limitReached,
              required ownerId,
            }) async {
              handledCount++;
              return true;
            },
      );
      expect(handledCount, 1);
      expect(asrApi.pollCalls, 1);
      expect(service.hasPending, isFalse);
      expect(await file.exists(), isFalse);
    },
  );

  test(
    'server job failure rotates mediaReference and idempotencyKey for next retry',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final dir = await Directory.systemTemp.createTemp('craft_long_fail_');
      addTearDown(() => deleteTempDir(dir));
      final file = File(p.join(dir.path, 'take.wav'))
        ..writeAsBytesSync(List<int>.filled(1024, 3));

      final env = _Env(db);
      final uploadApi = _FakeUploadApi();
      final asrApi = _FakeAsrApi()
        ..pollResults.addAll([
          (_) async => const AsrLongFormJob(
            jobId: 'job-1',
            status: AsrLongFormJobStatus.failed,
            failure: AsrLongFormFailure(
              category: 'provider_failure',
              retryable: true,
              message: 'bad audio',
            ),
          ),
          (_) async => const AsrLongFormJob(
            jobId: 'job-1',
            status: AsrLongFormJobStatus.completed,
            transcript: AsrLongFormTranscript(text: 'Recovered text.'),
          ),
        ]);
      final service = CraftLongAudioService(
        env: env,
        readAsrApi: () => asrApi,
        readUploadApi: () => uploadApi,
        sleep: (_) async {},
      );
      addTearDown(service.dispose);

      await service.run(
        (
          path: file.path,
          originatingUserId: 'u1',
          durationMs: 300000,
          byteLength: 1024,
          limitReached: true,
        ),
        onTranscribed:
            ({
              required text,
              required detectedLanguage,
              required durationMs,
              required limitReached,
              required ownerId,
            }) async => true,
      );

      expect(env.state.failure, isA<CraftLongAudioUploadFailure>());
      expect(env.state.hasPendingLongAudio, isTrue);

      await service.retry(
        onTranscribed:
            ({
              required text,
              required detectedLanguage,
              required durationMs,
              required limitReached,
              required ownerId,
            }) async => true,
      );
      expect(uploadApi.refs, hasLength(2));
      expect(uploadApi.refs[0], isNot(uploadApi.refs[1]));
      expect(asrApi.submitKeys[0], isNot(asrApi.submitKeys[1]));
      expect(service.hasPending, isFalse);
    },
  );

  test('discard clears pending state and deletes temp file', () async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    final dir = await Directory.systemTemp.createTemp('craft_long_discard_');
    addTearDown(() => deleteTempDir(dir));
    final file = File(p.join(dir.path, 'take.wav'))
      ..writeAsBytesSync(List<int>.filled(1024, 4));

    final env = _Env(db);
    final uploadApi = _FakeUploadApi()..failRemaining = 1;
    final asrApi = _FakeAsrApi();
    final service = CraftLongAudioService(
      env: env,
      readAsrApi: () => asrApi,
      readUploadApi: () => uploadApi,
      sleep: (_) async {},
    );
    addTearDown(service.dispose);

    await service.run(
      (
        path: file.path,
        originatingUserId: 'u1',
        durationMs: 240000,
        byteLength: 1024,
        limitReached: false,
      ),
      onTranscribed:
          ({
            required text,
            required detectedLanguage,
            required durationMs,
            required limitReached,
            required ownerId,
          }) async => true,
    );
    expect(env.state.longAudioPhase, isNull);
    expect(service.hasPending, isTrue);
    expect(await file.exists(), isTrue);

    await service.discard();
    expect(service.hasPending, isFalse);
    expect(env.state.hasPendingLongAudio, isFalse);
    expect(env.state.failure, isNull);
    expect(await file.exists(), isFalse);
  });

  test('sets uploading then transcribing phases', () async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    final dir = await Directory.systemTemp.createTemp('craft_long_phases_');
    addTearDown(() => deleteTempDir(dir));
    final file = File(p.join(dir.path, 'take.m4a'))
      ..writeAsBytesSync(List<int>.filled(512, 9));

    final env = _Env(db);
    final phases = <CraftLongAudioPhase?>[];
    final service = CraftLongAudioService(
      env: env,
      readAsrApi: () => _FakeAsrApi()
        ..submitResults.add(() async {
          phases.add(env.state.longAudioPhase);
          return const AsrLongFormJob(
            jobId: 'job-p',
            status: AsrLongFormJobStatus.accepted,
          );
        }),
      readUploadApi: () => _FakeUploadApi(),
      sleep: (_) async {},
    );
    addTearDown(service.dispose);

    expect(craftLongAudioContentTypeForPath(file.path), 'audio/mp4');
    await service.run(
      (
        path: file.path,
        originatingUserId: 'u1',
        durationMs: 185000,
        byteLength: 512,
        limitReached: false,
      ),
      onTranscribed:
          ({
            required text,
            required detectedLanguage,
            required durationMs,
            required limitReached,
            required ownerId,
          }) async => true,
    );
    expect(phases, [CraftLongAudioPhase.transcribing]);
  });
}
