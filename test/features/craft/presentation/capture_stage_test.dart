import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:record/record.dart';

import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/audio/mic_capture_session.dart';
import 'package:enjoy_player/core/audio/mic_recorder.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/craft/application/craft_controller.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/craft/domain/craft_synthesizer.dart';
import 'package:enjoy_player/features/craft/domain/craft_transcriber.dart';
import 'package:enjoy_player/features/craft/domain/craft_translator.dart';
import 'package:enjoy_player/features/craft/domain/translation_style.dart';
import 'package:enjoy_player/features/craft/presentation/capture_stage.dart';
import 'package:enjoy_player/features/craft/presentation/capture_stage_recording_view.dart';
import 'package:enjoy_player/features/craft/application/craft_library_repository_provider.dart';
import 'package:enjoy_player/features/craft/data/craft_library_repository.dart';
import 'package:enjoy_player/features/shadow_reading/application/recording_input_device_controller.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import '../../../support/test_path_provider.dart';
import '../../../helpers/temp_dir_cleanup.dart';

class _AuthSignedInCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(
    profile: UserProfile(id: 'test-user', email: 't@example.com', name: 'Test'),
  );
}

class _FakePrefsCtrl extends AppPreferencesCtrl {
  @override
  Future<AppPreferencesState> build() async => const AppPreferencesState(
    locale: Locale('en'),
    learningLanguage: 'en-US',
    nativeLanguage: 'zh-CN',
  );
}

class _FakeTranslator implements CraftTranslator {
  @override
  Future<String> translate({
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
    TranslationStyle style = TranslationStyle.auto,
    String? customPrompt,
  }) async => 'translated result';
}

class _FakeSynthesizer implements CraftSynthesizer {
  @override
  Future<CraftSynthesisResult> synthesize({
    required String text,
    required String language,
    String? voice,
  }) async => CraftSynthesisResult(
    audioBytes: Uint8List.fromList(const [1, 2, 3, 4]),
    format: 'wav',
    wordBoundaries: const [],
  );
}

class _FakeTranscriber implements CraftTranscriber {
  @override
  Future<String> transcribe({
    required Uint8List audioBytes,
    String? language,
  }) async => 'I had a great day today.';
}

class _FakeLibraryRepository implements CraftLibraryRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeMicRecorder implements MicRecorder {
  RecordConfig? lastConfig;
  String? lastPath;

  @override
  Future<bool> hasPermission() async => true;

  @override
  Future<void> start(RecordConfig config, {required String path}) async {
    lastConfig = config;
    lastPath = path;
  }

  @override
  Future<String?> stop() async => null;

  @override
  Stream<Amplitude> onAmplitudeChanged([Duration? interval]) =>
      const Stream<Amplitude>.empty();

  @override
  Future<void> dispose() async {}
}

class _FakeDeviceCtrl extends RecordingInputDeviceCtrl {
  @override
  Future<RecordingInputDeviceState> build() async =>
      const RecordingInputDeviceState(
        devices: [InputDevice(id: 'mic-9', label: 'Test Mic')],
        selectedId: 'mic-9',
        persistedId: 'mic-9',
      );
}

Widget _harness({required List<Override> overrides, required Widget child}) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

List<Override> _baseOverrides() => [
  authCtrlProvider.overrideWith(_AuthSignedInCtrl.new),
  appPreferencesCtrlProvider.overrideWith(_FakePrefsCtrl.new),
  craftTranslatorProvider.overrideWithValue(_FakeTranslator()),
  craftSynthesizerProvider.overrideWithValue(_FakeSynthesizer()),
  craftTranscriberProvider.overrideWithValue(_FakeTranscriber()),
  craftLibraryRepositoryProvider.overrideWithValue(_FakeLibraryRepository()),
];

void main() {
  testWidgets(
    'CaptureStage idle state shows mic button, title, and type link',
    (tester) async {
      await tester.pumpWidget(
        _harness(overrides: _baseOverrides(), child: const CaptureStage()),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(EnjoyIcons.micFill), findsOneWidget);

      expect(find.text("Say what's on your mind"), findsOneWidget);

      expect(find.text('Type instead'), findsOneWidget);
    },
  );

  testWidgets('CaptureStage shows language pair in idle state', (tester) async {
    await tester.pumpWidget(
      _harness(overrides: _baseOverrides(), child: const CaptureStage()),
    );
    await tester.pumpAndSettle();

    expect(find.text('English'), findsWidgets);
    expect(find.text('—'), findsNothing);
  });

  testWidgets('CaptureStage type instead toggles to text input', (
    tester,
  ) async {
    await tester.pumpWidget(
      _harness(overrides: _baseOverrides(), child: const CaptureStage()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Type instead'));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets(
    'CaptureStage stuck isCapturing shows Cancel and Cancel clears flag',
    (tester) async {
      await tester.pumpWidget(
        _harness(overrides: _baseOverrides(), child: const CaptureStage()),
      );
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(CaptureStage)),
      );
      container.read(craftControllerProvider.notifier).startCapture();
      await tester.pump();

      expect(find.text('Stop'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(container.read(craftControllerProvider).isCapturing, isFalse);
      expect(find.byIcon(EnjoyIcons.micFill), findsOneWidget);
    },
  );

  testWidgets('CaptureStage back from text fallback returns to mic idle view', (
    tester,
  ) async {
    await tester.pumpWidget(
      _harness(overrides: _baseOverrides(), child: const CaptureStage()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Type instead'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);

    await tester.tap(find.text("Say what's on your mind"));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsNothing);
    expect(find.byIcon(EnjoyIcons.micFill), findsOneWidget);
  });

  testWidgets(
    'CaptureStage text fallback submit calls useTextInput on controller',
    (tester) async {
      await tester.pumpWidget(
        _harness(overrides: _baseOverrides(), child: const CaptureStage()),
      );
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(CaptureStage)),
      );

      await tester.tap(find.text('Type instead'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'hello world');
      await tester.tap(find.text('Generate audio'));
      await tester.pumpAndSettle();

      expect(
        container.read(craftControllerProvider).sourceText,
        equals('hello world'),
      );
    },
  );

  testWidgets('CaptureStage text fallback submit ignores empty text', (
    tester,
  ) async {
    await tester.pumpWidget(
      _harness(overrides: _baseOverrides(), child: const CaptureStage()),
    );
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(CaptureStage)),
    );

    await tester.tap(find.text('Type instead'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Generate audio'));
    await tester.pumpAndSettle();

    expect(container.read(craftControllerProvider).sourceText, isEmpty);
  });

  testWidgets('CaptureStage shows failure card when state.failure is set', (
    tester,
  ) async {
    await tester.pumpWidget(
      _harness(overrides: _baseOverrides(), child: const CaptureStage()),
    );
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(CaptureStage)),
    );

    container.read(craftControllerProvider.notifier).state = container
        .read(craftControllerProvider)
        .copyWith(failure: const CraftTranslateFailure());
    await tester.pumpAndSettle();

    expect(find.byIcon(EnjoyIcons.errorFill), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('CaptureStage failure card sign-in action shows sign-in button', (
    tester,
  ) async {
    await tester.pumpWidget(
      _harness(overrides: _baseOverrides(), child: const CaptureStage()),
    );
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(CaptureStage)),
    );

    container.read(craftControllerProvider.notifier).state = container
        .read(craftControllerProvider)
        .copyWith(failure: const CraftSignInRequiredFailure());
    await tester.pumpAndSettle();

    expect(find.text('Sign in to use Craft'), findsWidgets);
  });

  testWidgets(
    'CaptureStage shows transcribing indicator when state.isTranscribing',
    (tester) async {
      await tester.pumpWidget(
        _harness(overrides: _baseOverrides(), child: const CaptureStage()),
      );
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(CaptureStage)),
      );

      container.read(craftControllerProvider.notifier).state = container
          .read(craftControllerProvider)
          .copyWith(isTranscribing: true);
      await tester.pump();

      expect(find.byType(LoadingIcon), findsOneWidget);
      expect(find.text('Transcribing…'), findsOneWidget);
    },
  );

  testWidgets(
    'CaptureStage arms the recorder with the persisted microphone preference',
    (tester) async {
      final root = Directory.systemTemp.createTempSync('craft_capture_test_');
      addTearDown(() {
        deleteTempDir(root);
      });
      PathProviderPlatform.instance = TestPathProvider(root.path);

      final recorder = _FakeMicRecorder();
      final overrides = [
        ..._baseOverrides(),
        recordingInputDeviceCtrlProvider.overrideWith(_FakeDeviceCtrl.new),
        micCaptureSessionFactoryProvider.overrideWithValue(
          () => MicCaptureSession(recorderFactory: () => recorder),
        ),
      ];

      await tester.pumpWidget(
        _harness(overrides: overrides, child: const CaptureStage()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(EnjoyIcons.micFill));
      for (var i = 0; i < 20 && recorder.lastConfig == null; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }

      final config = recorder.lastConfig;
      expect(config, isNotNull);
      expect(config!.device?.id, 'mic-9');
      expect(config.sampleRate, 16000);
      expect(config.numChannels, 1);
      expect(recorder.lastPath, contains('craft_recordings'));

      await tester.pumpWidget(
        _harness(overrides: overrides, child: const SizedBox()),
      );
      await tester.pump();
    },
  );

  testWidgets(
    'CaptureRecordingView stays identical across amplitude and elapsed ticks',
    (tester) async {
      final root = Directory.systemTemp.createTempSync('craft_capture_iso_');
      addTearDown(() => deleteTempDir(root));
      PathProviderPlatform.instance = TestPathProvider(root.path);

      final ampController = StreamController<Amplitude>.broadcast();
      addTearDown(ampController.close);
      final recorder = _StreamAmpRecorder(ampController.stream);

      final overrides = [
        ..._baseOverrides(),
        recordingInputDeviceCtrlProvider.overrideWith(_FakeDeviceCtrl.new),
        micCaptureSessionFactoryProvider.overrideWithValue(
          () => MicCaptureSession(recorderFactory: () => recorder),
        ),
      ];

      await tester.pumpWidget(
        _harness(overrides: overrides, child: const CaptureStage()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(EnjoyIcons.micFill));
      for (
        var i = 0;
        i < 20 && find.byType(CaptureRecordingView).evaluate().isEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(find.byType(CaptureRecordingView), findsOneWidget);

      final viewBefore = tester.widget<CaptureRecordingView>(
        find.byType(CaptureRecordingView),
      );
      for (var i = 0; i < 10; i++) {
        ampController.add(Amplitude(current: -30.0 + i, max: 0));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump(const Duration(milliseconds: 200));

      expect(
        identical(
          viewBefore,
          tester.widget<CaptureRecordingView>(
            find.byType(CaptureRecordingView),
          ),
        ),
        isTrue,
      );

      await tester.pumpWidget(
        _harness(overrides: overrides, child: const SizedBox()),
      );
      await tester.pump();
    },
  );
}

class _StreamAmpRecorder extends _FakeMicRecorder {
  _StreamAmpRecorder(this._stream);

  final Stream<Amplitude> _stream;

  @override
  Stream<Amplitude> onAmplitudeChanged([Duration? interval]) => _stream;
}
