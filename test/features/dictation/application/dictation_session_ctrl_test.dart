import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/echo/echo_region_key.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/ai/application/ai_capability_providers.dart';
import 'package:enjoy_player/features/ai/domain/capabilities/asr_capability.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_request.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_result.dart';
import 'package:enjoy_player/features/dictation/application/dictation_providers.dart';
import 'package:enjoy_player/features/dictation/domain/dictation_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/temp_dir_cleanup.dart';

class _FakeAsrCapability implements AsrCapability {
  _FakeAsrCapability({this.textToReturn = ''});

  final String textToReturn;

  @override
  Future<AsrResult> transcribe(AsrRequest request) async {
    return AsrResult(text: textToReturn);
  }
}

class _DelegatingAsrCapability implements AsrCapability {
  _DelegatingAsrCapability({required this.shouldFail, required this.delegate});

  final bool Function() shouldFail;
  final AsrCapability delegate;

  @override
  Future<AsrResult> transcribe(AsrRequest request) {
    if (shouldFail()) {
      throw Exception('ASR network error');
    }
    return delegate.transcribe(request);
  }
}

class _CustomAsrCapability implements AsrCapability {
  _CustomAsrCapability(this._handler);

  final Future<AsrResult> Function(AsrRequest request) _handler;

  @override
  Future<AsrResult> transcribe(AsrRequest request) => _handler(request);
}

void main() {
  late AppDatabase db;
  late Directory tempDir;

  setUp(() async {
    db = AppDatabase(executor: NativeDatabase.memory());
    tempDir = await Directory.systemTemp.createTemp('dictation_test_');
  });

  tearDown(() async {
    await db.close();
    deleteTempDir(tempDir);
  });

  final provider = dictationSessionCtrlProvider(
    const EchoRegionKey(
      targetType: 'video',
      targetId: 'v-1',
      startMs: 1000,
      durationMs: 2000,
      referenceText: 'Hello world',
      language: 'en',
    ),
  );

  RecordingRow take(String id, String path) => RecordingRow(
    id: id,
    targetType: 'video',
    targetId: 'v-1',
    referenceStart: 1000,
    referenceDuration: 2000,
    referenceText: 'Hello world',
    language: 'en',
    localPath: path,
    duration: 2000,
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  test('checkTextAnswer computes diff and inserts row in dictations', () async {
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    container.listen(provider, (_, _) {});
    final ctrl = container.read(provider.notifier);

    ctrl.setInputMode(DictationInputMode.text);
    ctrl.updateTextDraft('hello world');
    await ctrl.checkTextAnswer();

    final state = container.read(provider);
    expect(state.status, DictationAttemptStatus.checked);
    expect(state.activeDiff?.accuracy, 100);
    expect(state.activeDiff?.correctWords, 2);

    final saved = await db.dictationDao
        .watchByEchoRegion('video', 'v-1', 1000, 2000)
        .first;
    expect(saved, hasLength(1));
    expect(saved.single.userInput, 'hello world');
    expect(saved.single.accuracy, 100);
  });

  test('tryAgain clears selectedHistoricalAttempt and activeDiff', () async {
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    container.listen(provider, (_, _) {});
    final ctrl = container.read(provider.notifier);

    final historical = DictationRow(
      id: 'h-1',
      targetType: 'video',
      targetId: 'v-1',
      referenceStartMs: 1000,
      referenceDurationMs: 2000,
      referenceText: 'Hello world',
      language: 'en',
      userInput: 'hello',
      accuracy: 50,
      correctWords: 1,
      missedWords: 1,
      extraWords: 0,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    ctrl.selectHistoricalAttempt(historical);
    expect(container.read(provider).status, DictationAttemptStatus.checked);

    ctrl.tryAgain();
    final state = container.read(provider);
    expect(state.status, DictationAttemptStatus.idle);
    expect(state.activeDiff, isNull);
    expect(state.selectedHistoricalAttempt, isNull);
  });

  test(
    'onVoiceTakeRecorded transcribes take and handles failure retry',
    () async {
      final audioFile = File('${tempDir.path}/take.wav');
      await audioFile.writeAsBytes([0, 1, 2, 3]);

      var shouldFail = true;
      final dynamicAsr = _FakeAsrCapability(textToReturn: 'hello world');

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          asrCapabilityProvider.overrideWith(
            (ref) => _DelegatingAsrCapability(
              shouldFail: () => shouldFail,
              delegate: dynamicAsr,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.listen(provider, (_, _) {});
      final ctrl = container.read(provider.notifier);

      await ctrl.onVoiceTakeRecorded(take('rec-1', audioFile.path));
      expect(container.read(provider).status, DictationAttemptStatus.failed);
      expect(
        container.read(provider).error,
        DictationError.transcriptionFailed,
      );
      expect(container.read(provider).lastVoiceRecording, isNotNull);

      shouldFail = false;
      await ctrl.retryVoiceTranscription();

      final state = container.read(provider);
      expect(state.status, DictationAttemptStatus.checked);
      expect(state.activeDiff?.accuracy, 100);
      expect(state.error, isNull);

      final saved = await db.dictationDao
          .watchByEchoRegion('video', 'v-1', 1000, 2000)
          .first;
      expect(saved, hasLength(1));
      expect(saved.single.userInput, 'hello world');
    },
  );

  test(
    'empty or blank ASR result enters failed status and does not insert row',
    () async {
      final audioFile = File('${tempDir.path}/take_empty.wav');
      await audioFile.writeAsBytes([0, 1, 2, 3]);

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          asrCapabilityProvider.overrideWithValue(
            _FakeAsrCapability(textToReturn: '   '),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.listen(provider, (_, _) {});
      final ctrl = container.read(provider.notifier);

      await ctrl.onVoiceTakeRecorded(take('rec-empty', audioFile.path));

      final state = container.read(provider);
      expect(state.status, DictationAttemptStatus.failed);
      expect(state.error, DictationError.noSpeechDetected);
      expect(state.lastVoiceRecording?.id, 'rec-empty');

      final saved = await db.dictationDao
          .watchByEchoRegion('video', 'v-1', 1000, 2000)
          .first;
      expect(saved, isEmpty);
    },
  );

  test(
    'voice dispatch and completion stay bound to the capturing database',
    () async {
      final nextDb = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(nextDb.close);
      final audioFile = File('${tempDir.path}/retell.wav');
      await audioFile.writeAsBytes([0, 1]);
      final asrEntered = Completer<void>();
      final asrResult = Completer<AsrResult>();
      var asrRequests = 0;
      final asrOverride = asrCapabilityProvider.overrideWithValue(
        _CustomAsrCapability((_) {
          if (++asrRequests > 1) {
            return Future.value(const AsrResult(text: 'hello world'));
          }
          asrEntered.complete();
          return asrResult.future;
        }),
      );
      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db), asrOverride],
      );
      addTearDown(container.dispose);
      container.listen(provider, (_, _) {});
      final ctrl = container.read(provider.notifier);
      const region = EchoRegionKey(
        targetType: 'video',
        targetId: 'v-1',
        startMs: 1000,
        durationMs: 2000,
        referenceText: 'Hello world',
        language: 'en',
      );
      final row = take('retell', audioFile.path);
      final dispatchFirst = container.read(
        dictationVoiceTakeDispatcherProvider,
      );
      container.updateOverrides([
        appDatabaseProvider.overrideWithValue(nextDb),
        asrOverride,
      ]);
      await dispatchFirst(region, row);
      expect(asrEntered.isCompleted, isFalse);

      final dispatchNext = container.read(dictationVoiceTakeDispatcherProvider);
      final completion = dispatchNext(region, row);
      await asrEntered.future;
      expect(
        container.read(provider).status,
        DictationAttemptStatus.transcribingVoice,
      );
      container.updateOverrides([
        appDatabaseProvider.overrideWithValue(db),
        asrOverride,
      ]);
      await ctrl.retryVoiceTranscription();
      expect(asrRequests, 1);
      final reset = container.read(provider);
      expect(reset.status, DictationAttemptStatus.idle);
      expect(reset.lastVoiceRecording, isNull);
      expect(reset.selectedTake, isNull);

      asrResult.complete(const AsrResult(text: 'hello world'));
      await completion;
      expect(container.read(provider).status, DictationAttemptStatus.idle);

      expect(
        await db.dictationDao.watchByTarget('video', 'v-1').first,
        isEmpty,
      );
      expect(
        await nextDb.dictationDao.watchByTarget('video', 'v-1').first,
        isEmpty,
      );

      await ctrl.onVoiceTakeRecorded(take('new-retell', audioFile.path));
      expect(asrRequests, 2);
      expect(container.read(provider).status, DictationAttemptStatus.checked);
      expect(
        await db.dictationDao.watchByTarget('video', 'v-1').first,
        hasLength(1),
      );
    },
  );

  test(
    'an old ASR failure cannot restore retry after an account switch',
    () async {
      final nextDb = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(nextDb.close);
      final audioFile = File('${tempDir.path}/retell-fail.wav');
      await audioFile.writeAsBytes([0, 1]);
      final asrResult = Completer<AsrResult>();
      final asrEntered = Completer<void>();
      final asrOverride = asrCapabilityProvider.overrideWithValue(
        _CustomAsrCapability((_) {
          asrEntered.complete();
          return asrResult.future;
        }),
      );
      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db), asrOverride],
      );
      addTearDown(container.dispose);
      container.listen(provider, (_, _) {});
      final ctrl = container.read(provider.notifier);

      final completion = ctrl.onVoiceTakeRecorded(
        take('retell-fail', audioFile.path),
      );
      await asrEntered.future;
      container.updateOverrides([
        appDatabaseProvider.overrideWithValue(nextDb),
        asrOverride,
      ]);
      asrResult.completeError(StateError('ASR failed in the previous account'));
      await completion;

      final state = container.read(provider);
      expect(state.status, DictationAttemptStatus.idle);
      expect(state.error, isNull);
      expect(state.lastVoiceRecording, isNull);
    },
  );

  test('overlapping voice takes ignore stale results', () async {
    final audioFile1 = File('${tempDir.path}/take1.wav');
    await audioFile1.writeAsBytes([0, 1]);
    final audioFile2 = File('${tempDir.path}/take2.wav');
    await audioFile2.writeAsBytes([2, 3]);

    final completer1 = Completer<AsrResult>();
    final completer2 = Completer<AsrResult>();

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        asrCapabilityProvider.overrideWith(
          (ref) => _CustomAsrCapability((req) {
            if (req.filename == 'take1.wav') return completer1.future;
            return completer2.future;
          }),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(provider, (_, _) {});
    final ctrl = container.read(provider.notifier);

    final future1 = ctrl.onVoiceTakeRecorded(take('rec-1', audioFile1.path));
    final future2 = ctrl.onVoiceTakeRecorded(take('rec-2', audioFile2.path));

    completer2.complete(const AsrResult(text: 'second take wins'));
    await future2;

    expect(
      container.read(provider).selectedHistoricalAttempt?.userInput,
      'second take wins',
    );

    completer1.complete(const AsrResult(text: 'stale first take'));
    await future1;

    expect(
      container.read(provider).selectedHistoricalAttempt?.userInput,
      'second take wins',
    );

    final saved = await db.dictationDao
        .watchByEchoRegion('video', 'v-1', 1000, 2000)
        .first;
    expect(saved, hasLength(1));
    expect(saved.single.userInput, 'second take wins');
  });

  test(
    'disposing the session prevents background ASR from updating state',
    () async {
      final audioFile = File('${tempDir.path}/take_dispose.wav');
      await audioFile.writeAsBytes([0, 1]);

      final completer = Completer<AsrResult>();
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          asrCapabilityProvider.overrideWith(
            (ref) => _CustomAsrCapability((_) => completer.future),
          ),
        ],
      );
      container.listen(provider, (_, _) {});
      final ctrl = container.read(provider.notifier);

      final future = ctrl.onVoiceTakeRecorded(take('rec-disp', audioFile.path));
      expect(
        container.read(provider).status,
        DictationAttemptStatus.transcribingVoice,
      );

      container.dispose();

      completer.complete(const AsrResult(text: 'hello after dispose'));
      await expectLater(future, completes);
    },
  );

  test(
    'checkTextAnswer persistence failure reports DictationError.saveFailed',
    () async {
      final closedDb = AppDatabase(executor: NativeDatabase.memory());
      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(closedDb)],
      );
      addTearDown(container.dispose);
      container.listen(provider, (_, _) {});
      final ctrl = container.read(provider.notifier);
      ctrl.setInputMode(DictationInputMode.text);
      ctrl.updateTextDraft('hello world');

      await closedDb.customSelect('SELECT 1').get();
      await closedDb.close();
      await ctrl.checkTextAnswer();

      final state = container.read(provider);
      expect(state.status, DictationAttemptStatus.failed);
      expect(state.error, DictationError.saveFailed);
    },
  );
}
