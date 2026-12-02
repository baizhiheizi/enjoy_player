import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_dropdown_field.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/craft/application/craft_controller.dart';
import 'package:enjoy_player/features/craft/domain/craft_synthesizer.dart';
import 'package:enjoy_player/features/craft/domain/craft_translator.dart';
import 'package:enjoy_player/features/craft/domain/translation_style.dart';
import 'package:enjoy_player/features/craft/domain/tts_voice_catalog.dart';
import 'package:enjoy_player/features/craft/presentation/audio_stage_preview_player.dart';
import 'package:enjoy_player/features/craft/presentation/synthesize_tool.dart';
import 'package:enjoy_player/features/craft/presentation/translate_tool.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_preview_player.dart';
import 'package:enjoy_player/features/craft/application/craft_library_repository_provider.dart';
import 'package:enjoy_player/features/craft/data/craft_library_repository.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';

class _AuthSignedInCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(
    profile: UserProfile(id: 'test-user', email: 't@example.com', name: 'Test'),
  );
}

class _AuthSignedOutCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedOut();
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
    TranslationStyle style = TranslationStyle.natural,
    String? customPrompt,
  }) async => 'translated result';
}

class _SequentialTranslator extends _FakeTranslator {
  int calls = 0;

  @override
  Future<String> translate({
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
    TranslationStyle style = TranslationStyle.natural,
    String? customPrompt,
  }) async => 'translation ${++calls}';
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

/// Minimal fake that satisfies the provider type without a real DB.
class _FakeLibraryRepository implements CraftLibraryRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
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

List<Override> _baseOverrides({
  AuthCtrl Function()? auth,
  CraftTranslator? translator,
}) => [
  authCtrlProvider.overrideWith(auth ?? _AuthSignedInCtrl.new),
  appPreferencesCtrlProvider.overrideWith(_FakePrefsCtrl.new),
  craftTranslatorProvider.overrideWithValue(translator ?? _FakeTranslator()),
  craftSynthesizerProvider.overrideWithValue(_FakeSynthesizer()),
  craftLibraryRepositoryProvider.overrideWithValue(_FakeLibraryRepository()),
];

void main() {
  group('TranslateTool', () {
    testWidgets('renders title, language row, style picker, and input', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(overrides: _baseOverrides(), child: const TranslateTool()),
      );
      await tester.pumpAndSettle();

      expect(find.text('Translate'), findsNWidgets(2));

      expect(find.text('Source language'), findsOneWidget);
      expect(find.text('Learning language'), findsOneWidget);

      expect(find.text('Style'), findsOneWidget);

      expect(find.text('Source text'), findsOneWidget);

      expect(find.byIcon(EnjoyIcons.swap), findsOneWidget);

      expect(find.byIcon(EnjoyIcons.paste), findsOneWidget);
    });

    testWidgets('translate button is disabled when source text is empty', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(overrides: _baseOverrides(), child: const TranslateTool()),
      );
      await tester.pumpAndSettle();

      final button = find.widgetWithIcon(FilledButton, EnjoyIcons.translate);
      expect(button, findsOneWidget);

      final filledButton = tester.widget<FilledButton>(button);
      expect(filledButton.onPressed, isNull);
    });

    testWidgets('entering text enables the translate button', (tester) async {
      await tester.pumpWidget(
        _harness(overrides: _baseOverrides(), child: const TranslateTool()),
      );
      await tester.pumpAndSettle();

      final textField = find.byType(TextField).first;
      await tester.enterText(textField, 'Hello world, this is a test sentence');
      await tester.pumpAndSettle();

      final button = find.widgetWithIcon(FilledButton, EnjoyIcons.translate);
      final filledButton = tester.widget<FilledButton>(button);
      expect(filledButton.onPressed, isNotNull);
    });

    testWidgets('shows translated text section after translation', (
      tester,
    ) async {
      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: _baseOverrides(),
          child: MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SingleChildScrollView(
                child: Consumer(
                  builder: (context, ref, _) {
                    container = ProviderScope.containerOf(context);
                    return const TranslateTool();
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final controller = container.read(craftControllerProvider.notifier);
      controller
        ..setSourceLanguage('zh-CN')
        ..setTargetLanguage('en-US')
        ..setSourceText('Hello world, this is a test sentence');
      await tester.pumpAndSettle();

      final button = find.widgetWithIcon(FilledButton, EnjoyIcons.translate);
      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(find.text('Translated text'), findsOneWidget);
      expect(find.text('Copy'), findsOneWidget);
      expect(find.text('Use translated text'), findsOneWidget);

      expect(find.text('translated result'), findsOneWidget);
    });

    testWidgets('new translation reaches an unfocused edited result field', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(overrides: _baseOverrides(), child: const TranslateTool()),
      );
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(TranslateTool)),
      );
      final controller = container.read(craftControllerProvider.notifier);
      controller.setTranslatedText('old translation');
      await tester.pumpAndSettle();

      final result = find.byType(TextField).last;
      await tester.enterText(result, 'edited translation');
      await tester.pumpAndSettle();
      controller.setTranslatedText('new translation');
      await tester.pump();
      expect(
        tester.widget<TextField>(result).controller!.text,
        'edited translation',
      );

      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(result).controller!.text,
        'new translation',
      );
    });

    testWidgets('Re-translate replaces a focused edited result', (
      tester,
    ) async {
      final translator = _SequentialTranslator();
      await tester.pumpWidget(
        _harness(
          overrides: _baseOverrides(translator: translator),
          child: const TranslateTool(),
        ),
      );
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(TranslateTool)),
      );
      final controller = container.read(craftControllerProvider.notifier);
      controller
        ..setSourceLanguage('zh-CN')
        ..setTargetLanguage('en-US')
        ..setSourceText('Some source text to translate')
        ..setTranslatedText('first translation');
      await tester.pumpAndSettle();

      final result = find.byType(TextField).last;
      await tester.enterText(result, 'my edited translation');
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus!.hasFocus, isTrue);
      tester
          .widget<EnjoyButton>(find.widgetWithText(EnjoyButton, 'Re-translate'))
          .onPressed!();
      await tester.pumpAndSettle();

      expect(translator.calls, 1);
      expect(
        container.read(craftControllerProvider).translatedText,
        'translation 1',
      );
      expect(
        tester.widget<TextField>(result).controller!.text,
        'translation 1',
      );
    });

    testWidgets('source input follows an external state restore', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(overrides: _baseOverrides(), child: const TranslateTool()),
      );
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(TranslateTool)),
      );
      container
          .read(craftControllerProvider.notifier)
          .setSourceText('restored source');
      await tester.pumpAndSettle();
      expect(find.text('restored source'), findsOneWidget);
    });

    testWidgets('language picker ignores selection after tool unmounts', (
      tester,
    ) async {
      final showTool = ValueNotifier<bool>(true);
      addTearDown(showTool.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: _baseOverrides(),
          child: MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: ValueListenableBuilder<bool>(
                valueListenable: showTool,
                builder: (context, visible, _) =>
                    visible ? const TranslateTool() : const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(TranslateTool)),
      );
      final original = container.read(craftControllerProvider).sourceLanguage;
      await tester.tap(find.text('Source language'));
      await tester.pumpAndSettle();
      showTool.value = false;
      await tester.pump();
      await tester.ensureVisible(find.text('Spanish (Spain)'));
      await tester.tap(find.text('Spanish (Spain)'));
      await tester.pumpAndSettle();
      expect(container.read(craftControllerProvider).sourceLanguage, original);
      expect(tester.takeException(), isNull);
    });

    testWidgets('custom style shows custom prompt field', (tester) async {
      await tester.pumpWidget(
        _harness(overrides: _baseOverrides(), child: const TranslateTool()),
      );
      await tester.pumpAndSettle();

      final dropdown = find.byType(EnjoyDropdownField<TranslationStyle>);
      expect(dropdown, findsOneWidget);
      await tester.tap(dropdown);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Custom').last);
      await tester.pumpAndSettle();

      expect(
        find.text('Enter your custom translation prompt…'),
        findsOneWidget,
      );
    });

    testWidgets('language tiles show uppercase language codes', (tester) async {
      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: _baseOverrides(),
          child: MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SingleChildScrollView(
                child: Consumer(
                  builder: (context, ref, _) {
                    container = ProviderScope.containerOf(context);
                    return const TranslateTool();
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final controller = container.read(craftControllerProvider.notifier);
      controller
        ..setSourceLanguage('zh-CN')
        ..setTargetLanguage('en-US');
      await tester.pumpAndSettle();

      expect(find.text('ZH-CN'), findsOneWidget);
      expect(find.text('EN-US'), findsOneWidget);
    });

    testWidgets('same-language guard renders the shared inline hint', (
      tester,
    ) async {
      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: _baseOverrides(),
          child: MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SingleChildScrollView(
                child: Consumer(
                  builder: (context, ref, _) {
                    container = ProviderScope.containerOf(context);
                    return const TranslateTool();
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final controller = container.read(craftControllerProvider.notifier);
      controller
        ..setSourceLanguage('en-US')
        ..setTargetLanguage('en-US')
        ..setSourceText('Hello world, this is a test sentence');
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithIcon(FilledButton, EnjoyIcons.translate));
      await tester.pumpAndSettle();

      expect(
        find.text('Looks like this is already in your learning language.'),
        findsOneWidget,
      );
    });
  });

  group('SynthesizeTool', () {
    testWidgets('renders title, language tile, voice picker, and input', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(overrides: _baseOverrides(), child: const SynthesizeTool()),
      );
      await tester.pumpAndSettle();

      expect(find.text('Synthesize'), findsNWidgets(2));

      expect(find.text('Learning language'), findsOneWidget);

      expect(find.text('Voice'), findsOneWidget);

      expect(find.text('Text to synthesize'), findsOneWidget);

      expect(find.byIcon(EnjoyIcons.paste), findsOneWidget);
    });

    testWidgets('synthesize button is disabled when text is empty', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(overrides: _baseOverrides(), child: const SynthesizeTool()),
      );
      await tester.pumpAndSettle();

      final button = find.widgetWithIcon(FilledButton, EnjoyIcons.speak);
      final filledButton = tester.widget<FilledButton>(button);
      expect(filledButton.onPressed, isNull);
    });

    testWidgets('entering text enables the synthesize button', (tester) async {
      await tester.pumpWidget(
        _harness(overrides: _baseOverrides(), child: const SynthesizeTool()),
      );
      await tester.pumpAndSettle();

      final textField = find.byType(TextField).first;
      await tester.enterText(textField, 'Hello world, this is a test sentence');
      await tester.pumpAndSettle();

      final button = find.widgetWithIcon(FilledButton, EnjoyIcons.speak);
      final filledButton = tester.widget<FilledButton>(button);
      expect(filledButton.onPressed, isNotNull);
    });

    testWidgets('external synth text waits until editing loses focus', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(overrides: _baseOverrides(), child: const SynthesizeTool()),
      );
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SynthesizeTool)),
      );
      final field = find.byType(TextField).first;
      await tester.enterText(field, 'my draft');
      await tester.pumpAndSettle();
      container
          .read(craftControllerProvider.notifier)
          .setSynthText('new script');
      await tester.pump();
      expect(tester.widget<TextField>(field).controller!.text, 'my draft');

      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).controller!.text, 'new script');
    });

    testWidgets('Use translated text replaces focused synthesis draft', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(
          overrides: _baseOverrides(),
          child: const Column(children: [TranslateTool(), SynthesizeTool()]),
        ),
      );
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SynthesizeTool)),
      );
      final controller = container.read(craftControllerProvider.notifier);
      controller.setTranslatedText('translated result');
      await tester.pumpAndSettle();
      final synthField = find
          .descendant(
            of: find.byType(SynthesizeTool),
            matching: find.byType(TextField),
          )
          .first;
      await tester.enterText(synthField, 'my draft');
      await tester.pumpAndSettle();

      tester
          .widget<EnjoyButton>(
            find.widgetWithText(EnjoyButton, 'Use translated text'),
          )
          .onPressed!();
      await tester.pumpAndSettle();
      expect(
        container.read(craftControllerProvider).synthText,
        'translated result',
      );
      expect(
        tester.widget<TextField>(synthField).controller!.text,
        'translated result',
      );
    });

    testWidgets('shows preview and save button after synthesis', (
      tester,
    ) async {
      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: _baseOverrides(),
          child: MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SingleChildScrollView(
                child: Consumer(
                  builder: (context, ref, _) {
                    container = ProviderScope.containerOf(context);
                    return const SynthesizeTool();
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final controller = container.read(craftControllerProvider.notifier);
      await container.read(authCtrlProvider.future);
      controller.setSynthText('Hello world, this is a test sentence');
      await tester.pumpAndSettle();
      await controller.synthesize();
      await tester.pumpAndSettle();

      expect(find.text('Preview'), findsAtLeast(1));

      expect(find.text('Save to library'), findsOneWidget);

      expect(find.byType(CraftPreviewPlayer), findsOneWidget);
      expect(find.byType(AudioStagePreviewPlayer), findsOneWidget);
      expect(find.byType(Slider), findsOneWidget);
      expect(find.byIcon(EnjoyIcons.play), findsOneWidget);
    });

    testWidgets('shows language code in uppercase', (tester) async {
      await tester.pumpWidget(
        _harness(overrides: _baseOverrides(), child: const SynthesizeTool()),
      );
      await tester.pumpAndSettle();

      expect(find.text('EN'), findsOneWidget);
    });

    testWidgets('signed-out failure offers the sign-in action', (tester) async {
      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: _baseOverrides(auth: _AuthSignedOutCtrl.new),
          child: MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SingleChildScrollView(
                child: Consumer(
                  builder: (context, ref, _) {
                    container = ProviderScope.containerOf(context);
                    return const SynthesizeTool();
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final controller = container.read(craftControllerProvider.notifier);
      await container.read(authCtrlProvider.future);
      controller.setSynthText('Hello world, this is a test sentence');
      await tester.pumpAndSettle();

      await controller.synthesize();
      await tester.pumpAndSettle();

      expect(find.text('Sign in to use Craft'), findsOneWidget);
      expect(find.widgetWithText(EnjoyButton, 'Sign in'), findsOneWidget);
    });

    testWidgets('shows OpenAI voices in VoicePicker under OpenAI BYOK', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(
          overrides: [
            ..._baseOverrides(),
            craftTtsVoiceCatalogProvider.overrideWithValue(
              const TtsVoiceCatalog.openAi(),
            ),
          ],
          child: const SynthesizeTool(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Alloy'), findsOneWidget);

      await tester.tap(find.byType(EnjoyDropdownField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nova').last);
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(SynthesizeTool)),
      );
      expect(container.read(craftControllerProvider).selectedVoice, 'nova');
    });
  });
}
