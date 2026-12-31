import 'dart:async';
import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:drift/native.dart';
import 'package:enjoy_player/core/audio/mic_recorder.dart';
import 'package:enjoy_player/core/echo/echo_region_key.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/shadow_reading/application/echo_practice_session.dart';
import 'package:enjoy_player/features/shadow_reading/application/recording_input_device_controller.dart';
import 'package:enjoy_player/features/shadow_reading/application/shadow_take_providers.dart';
import 'package:enjoy_player/features/shadow_reading/application/shadow_take_store.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/shadow_reading_panel.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/widgets/shadow_record_fab.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record/record.dart';

class _HangingMicRecorder implements MicRecorder {
  final Completer<bool> _permission = Completer<bool>();

  @override
  Future<bool> hasPermission() => _permission.future;

  @override
  Future<void> start(RecordConfig config, {required String path}) async {}

  @override
  Future<String?> stop() async => null;

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}

  @override
  Stream<Amplitude> onAmplitudeChanged([Duration? interval]) =>
      const Stream<Amplitude>.empty();

  @override
  Future<void> dispose() async {}
}

class _HangingStoreFactory extends ShadowTakeStoreFactory {
  _HangingStoreFactory({required super.db, required super.enqueueSync});

  @override
  ShadowTakeStore call({
    MicRecorder Function()? recorderFactory,
    Directory? takeDirectory,
  }) => super.call(
    recorderFactory: _HangingMicRecorder.new,
    takeDirectory: Directory.systemTemp.createTempSync('enjoy-takes'),
  );
}

class _NoopInputDeviceCtrl extends RecordingInputDeviceCtrl {
  @override
  Future<RecordingInputDeviceState> build() async =>
      const RecordingInputDeviceState(
        devices: [],
        selectedId: null,
        persistedId: null,
      );

  @override
  Future<void> refresh() async {}
}

Widget _host(Widget child) {
  return MaterialApp(
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: Center(child: child)),
  );
}

class _FakePlayerController extends PlayerController {
  PlaybackSession? _sessionOverride;

  @override
  PlaybackSession? build() => _sessionOverride;

  void setSession(PlaybackSession? next) {
    _sessionOverride = next;
    state = next;
  }
}

PlaybackSession _videoSession() => PlaybackSession(
  mediaId: 'media-1',
  dexieTargetType: 'Video',
  mediaType: 'video',
  mediaTitle: 'Test',
  durationSeconds: 60,
  currentTimeSeconds: 0,
  currentSegmentIndex: 0,
  language: 'en',
  startedAt: DateTime(2026),
  lastActiveAt: DateTime(2026),
);

const _panel = ShadowReadingPanel(
  region: EchoRegionKey(
    targetId: 'media-1',
    targetType: 'Video',
    language: 'en',
    startMs: 0,
    durationMs: 2000,
    referenceText: 'reference text',
  ),
  echoActive: true,
);

const _loopPanel = ShadowReadingPanel(
  region: EchoRegionKey(
    targetId: 'media-1',
    targetType: 'Video',
    language: 'en',
    startMs: 0,
    durationMs: 2000,
    referenceText: 'reference text',
  ),
  echoActive: true,
  takesRowInLoop: true,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late ProviderContainer container;
  late _FakePlayerController fakePlayer;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
    fakePlayer = _FakePlayerController();
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        playerControllerProvider.overrideWith(() => fakePlayer),
        recordingInputDeviceCtrlProvider.overrideWith(_NoopInputDeviceCtrl.new),
        shadowTakeStoreFactoryProvider.overrideWithValue(
          _HangingStoreFactory(
            db: db,
            enqueueSync: (SyncEntityType _, String _, SyncAction _) async {},
          ),
        ),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  testWidgets('unmounting standalone panel mid-pending cancels capture', (
    tester,
  ) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: _host(_panel)),
    );
    await tester.pump();
    expect(
      container.read(echoPracticeSessionProvider).isRecordingActive,
      isFalse,
    );

    await tester.tap(find.byType(ShadowRecordFab));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(
      container.read(echoPracticeSessionProvider).isRecordingActive,
      isTrue,
      reason: 'capture start is pending on the hanging permission future',
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _host(const SizedBox.shrink()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 10));

    expect(
      container.read(echoPracticeSessionProvider).isRecordingActive,
      isFalse,
      reason: 'releaseTarget cancels standalone capture on dispose',
    );
  });

  testWidgets(
    'unmounting player loop panel preserves active capture while echo mode is active',
    (tester) async {
      container.read(playerControllerProvider);
      fakePlayer.setSession(_videoSession());
      container
          .read(echoModeProvider.notifier)
          .activate(
            startLineIndex: 0,
            endLineIndex: 0,
            startTimeSeconds: 0,
            endTimeSeconds: 2,
          );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: _host(_loopPanel),
        ),
      );
      await tester.pump();

      unawaited(
        container.read(echoPracticeSessionProvider.notifier).toggleRecording(),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        container.read(echoPracticeSessionProvider).isRecordingActive,
        isTrue,
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: _host(const SizedBox.shrink()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 10));

      expect(
        container.read(echoPracticeSessionProvider).isRecordingActive,
        isTrue,
        reason: 'scrolling loop card offscreen preserves player capture',
      );

      container.read(echoModeProvider.notifier).deactivate();
      await tester.pump(const Duration(milliseconds: 10));

      expect(
        container.read(echoPracticeSessionProvider).isRecordingActive,
        isFalse,
        reason: 'deactivating echo mode cancels preserved player capture',
      );
    },
  );
}
