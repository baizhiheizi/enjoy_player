import 'dart:async';
import 'dart:io';

import 'package:azure_speech/azure_speech.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:enjoy_player/core/audio/recording_preview_player.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/ai/application/ai_capability_providers.dart';
import 'package:enjoy_player/features/ai/application/ai_services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:enjoy_player/features/ai/domain/capabilities/assessment_capability.dart';
import 'package:enjoy_player/features/ai/domain/models/assessment_request.dart';
import 'package:enjoy_player/features/ai/domain/models/assessment_result.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/application/craft_mini_echo_service.dart';
import 'package:enjoy_player/features/craft/application/craft_session_env.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';

import '../../../helpers/temp_dir_cleanup.dart';

final class _FakeSessionEnv implements CraftSessionEnv {
  _FakeSessionEnv(this.db) : userId = 'u1', state = const CraftEntriesState();
  @override
  int get accountEpoch => 0;

  final AppDatabase db;
  String? userId;
  bool mounted = true;
  CraftEntriesState state;
  final List<(SyncEntityType, String, SyncAction)> enqueued = [];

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
  ) async {
    enqueued.add((type, id, action));
  }
}

final class _FakeTakePreview implements RecordingPreviewPlayback {
  final _playing = StreamController<bool>.broadcast();
  String? _loadedPath;
  int playCalls = 0;
  int pauseCalls = 0;
  int stopCalls = 0;

  @override
  String? get loadedPath => _loadedPath;

  @override
  Stream<Duration> get position => const Stream.empty();

  @override
  Stream<Duration> get duration => const Stream.empty();

  @override
  Stream<bool> get playing => _playing.stream;

  @override
  Future<void> play(String path) async {
    playCalls++;
    _loadedPath = path;
    _playing.add(true);
  }

  @override
  Future<void> playOrPauseTake(String path) async {
    pauseCalls++;
    _playing.add(false);
  }

  @override
  Future<void> playClip(String path, Duration start, Duration end) async {}

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> stop() async {
    stopCalls++;
    _loadedPath = null;
    _playing.add(false);
  }

  @override
  Future<void> dispose() async {
    await _playing.close();
  }
}

final class _FakeAssessmentCapability implements AssessmentCapability {
  Completer<AssessmentResult>? gate;
  final Completer<void> assessStarted = Completer<void>();

  @override
  Future<AssessmentResult> assess(AssessmentRequest request) async {
    if (!assessStarted.isCompleted) assessStarted.complete();
    if (gate != null) return gate!.future;
    final raw = <String, dynamic>{
      'RecognitionStatus': 'Success',
      'NBest': [
        {
          'PronunciationAssessment': {
            'AccuracyScore': 92,
            'FluencyScore': 90,
            'CompletenessScore': 95,
            'PronScore': 91,
          },
          'Words': [
            {
              'Word': 'tight',
              'PronunciationAssessment': {
                'AccuracyScore': 88,
                'ErrorType': 'None',
              },
            },
          ],
        },
      ],
    };
    return AssessmentResult(
      detail: AzurePronunciationAssessmentResult.fromJson(raw),
      rawJson: raw,
    );
  }
}

CraftEntryModel _entry(String id) => CraftEntryModel(
  id: id,
  inputKind: CraftInputKind.text,
  inputMode: CraftInputMode.nativeOrMixed,
  sourceText: 'schedule is tight',
  targetLanguage: 'en-US',
  naturalText: 'The timeline is too tight.',
  conciseText: 'Too tight.',
  formalText: 'Our timeline is quite constrained.',
  createdAt: DateTime.utc(2026, 12, 7, 9),
  updatedAt: DateTime.utc(2026, 12, 7, 9),
);

CraftMiniEchoService _buildMiniEchoService({
  required CraftSessionEnv env,
  required RecordingPreviewPlayback Function() readPreviewPlayer,
  required AssessmentService Function() readAssessmentService,
  required Future<void> Function() beforePreview,
  required void Function(String entryId) focusEntry,
  required CraftEntryModel? Function(String entryId) readKnownEntry,
  required void Function(CraftEntryModel entry) updateKnownEntry,
  required bool Function() isCaptureBusy,
  required bool Function(String entryId) hasPendingTombstoneTimer,
  required Future<void> Function(String userId, AppDatabase db)
  recoverPendingTombstones,
  Future<Directory> Function()? resolveSupportDirectory,
}) {
  final takes = CraftMiniEchoTakeStore(
    env: env,
    readKnownEntry: readKnownEntry,
    hasPendingTombstoneTimer: hasPendingTombstoneTimer,
    recoverPendingTombstones: recoverPendingTombstones,
    resolveSupportDirectory: resolveSupportDirectory,
  );
  final preview = CraftMiniEchoTakePreview(
    env: env,
    readPreviewPlayer: readPreviewPlayer,
    beforePreview: beforePreview,
    focusEntry: focusEntry,
    takePathFor: takes.takePathFor,
  );
  return CraftMiniEchoService(
    env: env,
    takes: takes,
    preview: preview,
    readAssessmentService: readAssessmentService,
    focusEntry: focusEntry,
    updateKnownEntry: updateKnownEntry,
    isCaptureBusy: isCaptureBusy,
  );
}

void main() {
  test(
    'retainEchoTake stages .part, sweep removes unreferenced files, and pending delete survives until finalized',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final root = await Directory.systemTemp.createTemp('craft_echo_svc_');
      addTearDown(() => deleteTempDir(root));

      final entry = _entry('entry-1');
      await db.craftEntryDao.insertRow(entry.toRow());
      final env = _FakeSessionEnv(db);
      final preview = _FakeTakePreview();
      addTearDown(preview.dispose);
      final pendingTimers = <String>{};
      final known = <String, CraftEntryModel>{entry.id: entry};

      final container = ProviderContainer(
        overrides: [
          assessmentCapabilityProvider.overrideWithValue(
            _FakeAssessmentCapability(),
          ),
        ],
      );
      addTearDown(container.dispose);

      final service = _buildMiniEchoService(
        env: env,
        readPreviewPlayer: () => preview,
        readAssessmentService: () => container.read(assessmentServiceProvider),
        beforePreview: () async {},
        focusEntry: (_) {},
        readKnownEntry: (id) => known[id],
        updateKnownEntry: (e) => known[e.id] = e,
        isCaptureBusy: () => false,
        hasPendingTombstoneTimer: pendingTimers.contains,
        recoverPendingTombstones: (_, _) async {},
        resolveSupportDirectory: () async => root,
      );
      addTearDown(service.dispose);

      final srcWav = File(p.join(root.path, 'temp.wav'))
        ..writeAsBytesSync([1, 2, 3, 4]);
      final retained = await service.takes.retainEchoTake(
        entry.id,
        srcWav.path,
        userId: 'u1',
      );
      expect(retained, isNotNull);
      expect(await File(retained!).exists(), isTrue);
      await db.craftEntryDao.updateLastAssessment(
        entry.id,
        assessmentJson: null,
        assessmentVariant: 'natural',
        takePath: retained,
      );

      final orphan = File(
        p.join(root.path, 'craft_takes', 'u1', 'craft_echo_orphan.wav'),
      )..writeAsBytesSync([9]);
      final partOrphan = File(
        p.join(root.path, 'craft_takes', 'u1', 'craft_echo_old.wav.part'),
      )..writeAsBytesSync([8]);

      final pendingFile = File(
        p.join(root.path, 'craft_takes', 'u1', 'craft_echo_pending.wav'),
      )..writeAsBytesSync([7]);
      pendingTimers.add('pending-1');
      service.takes.recordPendingDelete(
        'pending-1',
        userId: 'u1',
        takePath: pendingFile.path,
      );

      await service.takes.sweepOrphanedTakes();

      expect(await File(retained).exists(), isTrue);
      expect(await pendingFile.exists(), isTrue);
      expect(await orphan.exists(), isFalse);
      expect(await partOrphan.exists(), isFalse);

      await service.takes.deleteRetainedTakeFile('pending-1');
      expect(await pendingFile.exists(), isFalse);
    },
  );

  test(
    'toggleTakePreview stops card playback, toggles play/pause, and aborts on account switch',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final root = await Directory.systemTemp.createTemp('craft_echo_prev_');
      addTearDown(() => deleteTempDir(root));

      final takeFile = File(p.join(root.path, 'take.wav'))
        ..writeAsBytesSync([1, 2, 3]);
      final entry = _entry('entry-1').copyWith(lastTakePath: takeFile.path);
      final env = _FakeSessionEnv(db);
      final preview = _FakeTakePreview();
      addTearDown(preview.dispose);
      final stopGate = Completer<void>();
      var cardStopCalls = 0;

      final container = ProviderContainer(
        overrides: [
          assessmentCapabilityProvider.overrideWithValue(
            _FakeAssessmentCapability(),
          ),
        ],
      );
      addTearDown(container.dispose);

      final service = _buildMiniEchoService(
        env: env,
        readPreviewPlayer: () => preview,
        readAssessmentService: () => container.read(assessmentServiceProvider),
        beforePreview: () async {
          cardStopCalls++;
          if (!stopGate.isCompleted) await stopGate.future;
        },
        focusEntry: (_) {},
        readKnownEntry: (_) => entry,
        updateKnownEntry: (_) {},
        isCaptureBusy: () => false,
        hasPendingTombstoneTimer: (_) => false,
        recoverPendingTombstones: (_, _) async {},
        resolveSupportDirectory: () async => root,
      );
      addTearDown(service.dispose);

      stopGate.complete();
      await service.preview.toggle(entry);
      expect(cardStopCalls, 1);
      expect(preview.playCalls, 1);
      expect(env.state.playingTakeEntryId, entry.id);

      await service.preview.toggle(entry);
      expect(preview.pauseCalls, 1);
      await pumpEventQueue();
      expect(env.state.playingTakeEntryId, isNull);

      env.userId = 'u2';
      final future = service.preview.toggle(entry);
      env.userId = 'u1';
      await future;
      expect(preview.playCalls, 1);
    },
  );

  test(
    'assessRecordedTake persists assessment and discards stale-account results',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final root = await Directory.systemTemp.createTemp('craft_echo_assess_');
      addTearDown(() => deleteTempDir(root));

      final entry = _entry('entry-1');
      await db.craftEntryDao.insertRow(entry.toRow());
      final env = _FakeSessionEnv(db);
      final preview = _FakeTakePreview();
      addTearDown(preview.dispose);
      final cap = _FakeAssessmentCapability();
      final known = <String, CraftEntryModel>{entry.id: entry};

      final container = ProviderContainer(
        overrides: [assessmentCapabilityProvider.overrideWithValue(cap)],
      );
      addTearDown(container.dispose);

      final service = _buildMiniEchoService(
        env: env,
        readPreviewPlayer: () => preview,
        readAssessmentService: () => container.read(assessmentServiceProvider),
        beforePreview: () async {},
        focusEntry: (_) {},
        readKnownEntry: (id) => known[id],
        updateKnownEntry: (e) => known[e.id] = e,
        isCaptureBusy: () => false,
        hasPendingTombstoneTimer: (_) => false,
        recoverPendingTombstones: (_, _) async {},
        resolveSupportDirectory: () async => root,
      );
      addTearDown(service.dispose);

      final wav1 = File(p.join(root.path, 'take1.wav'))
        ..writeAsBytesSync([1, 2, 3, 4]);
      final feedback = await service.assessRecordedTake(
        entry,
        wavPath: wav1.path,
        originatingUserId: 'u1',
      );
      expect(feedback, isNotNull);
      expect(feedback!.score, 91);
      expect(await wav1.exists(), isFalse);
      expect(env.state.echoFeedbackByEntry[entry.id]?.score, 91);
      expect(
        env.enqueued,
        contains((SyncEntityType.craftEntry, entry.id, SyncAction.update)),
      );

      final gate = Completer<AssessmentResult>();
      cap.gate = gate;
      final wav2 = File(p.join(root.path, 'take2.wav'))
        ..writeAsBytesSync([5, 6, 7, 8]);
      final staleFuture = service.assessRecordedTake(
        entry,
        wavPath: wav2.path,
        originatingUserId: 'u1',
      );
      await cap.assessStarted.future;
      env.userId = 'u2';
      final raw = <String, dynamic>{
        'RecognitionStatus': 'Success',
        'NBest': [
          {
            'PronunciationAssessment': {'PronScore': 77},
            'Words': const <Map<String, dynamic>>[],
          },
        ],
      };
      gate.complete(
        AssessmentResult(
          detail: AzurePronunciationAssessmentResult.fromJson(raw),
          rawJson: raw,
        ),
      );
      final stale = await staleFuture;
      expect(stale, isNull);
      expect(await wav2.exists(), isFalse);
      expect(env.state.assessingEchoEntryId, isNull);
    },
  );
}
