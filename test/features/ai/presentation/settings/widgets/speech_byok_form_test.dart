import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:enjoy_player/core/theme/widgets/enjoy_segmented_control.dart';
import 'package:enjoy_player/features/ai/domain/speech_byok_kind.dart';
import 'package:enjoy_player/features/ai/presentation/settings/widgets/byok_api_key_field.dart';
import 'package:enjoy_player/features/ai/presentation/settings/widgets/speech_byok_form.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );
}

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(_wrap(child));
  await tester.pump();
}

void main() {
  testWidgets('assessment mode hides vendor control and baseUrl/model fields', (
    tester,
  ) async {
    final apiKey = TextEditingController();
    final region = TextEditingController();
    await _pump(
      tester,
      SpeechByokForm(
        mode: SpeechByokFormMode.assessment,
        apiKeyController: apiKey,
        regionController: region,
        hasExistingKey: false,
      ),
    );

    expect(find.byType(EnjoySegmentedControl<SpeechByokKind>), findsNothing);
    expect(find.text('Vendor'), findsNothing);
    expect(find.text('Base URL'), findsNothing);
    expect(find.text('Whisper model'), findsNothing);
    expect(find.text('Azure subscription key'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(2));
    expect(find.byType(ByokApiKeyField), findsOneWidget);
  });

  testWidgets('assessment mode exposes Azure region field with hint text', (
    tester,
  ) async {
    final apiKey = TextEditingController();
    final region = TextEditingController();
    await _pump(
      tester,
      SpeechByokForm(
        mode: SpeechByokFormMode.assessment,
        apiKeyController: apiKey,
        regionController: region,
        hasExistingKey: false,
      ),
    );

    expect(find.text('Azure region'), findsOneWidget);
    expect(find.text('eastus'), findsOneWidget);
  });

  testWidgets(
    'speech + openAi shows EnjoySegmentedControl, baseUrl, model fields (no region)',
    (tester) async {
      final apiKey = TextEditingController();
      final region = TextEditingController();
      final baseUrl = TextEditingController();
      final model = TextEditingController();
      await _pump(
        tester,
        SpeechByokForm(
          mode: SpeechByokFormMode.speech,
          apiKeyController: apiKey,
          regionController: region,
          hasExistingKey: false,
          kind: SpeechByokKind.openAiCompatible,
          baseUrlController: baseUrl,
          modelController: model,
        ),
      );

      expect(
        find.byType(EnjoySegmentedControl<SpeechByokKind>),
        findsOneWidget,
      );
      expect(find.text('OpenAI Whisper'), findsOneWidget);
      expect(find.text('Azure Speech'), findsOneWidget);
      expect(find.byType(TextField), findsNWidgets(3));
      expect(find.byType(ByokApiKeyField), findsOneWidget);
      expect(find.text('Base URL'), findsOneWidget);
      expect(find.text('Whisper model'), findsOneWidget);
      expect(find.text('Azure region'), findsNothing);
    },
  );

  testWidgets(
    'speech + azureSpeech shows EnjoySegmentedControl and Azure region (no baseUrl/model)',
    (tester) async {
      final apiKey = TextEditingController();
      final region = TextEditingController();
      final baseUrl = TextEditingController();
      final model = TextEditingController();
      await _pump(
        tester,
        SpeechByokForm(
          mode: SpeechByokFormMode.speech,
          apiKeyController: apiKey,
          regionController: region,
          hasExistingKey: false,
          kind: SpeechByokKind.azureSpeech,
          baseUrlController: baseUrl,
          modelController: model,
        ),
      );

      expect(
        find.byType(EnjoySegmentedControl<SpeechByokKind>),
        findsOneWidget,
      );
      expect(find.text('Base URL'), findsNothing);
      expect(find.text('Whisper model'), findsNothing);
      expect(find.byType(TextField), findsNWidgets(2));
      expect(find.text('Azure region'), findsOneWidget);
      expect(find.text('Azure subscription key'), findsOneWidget);
    },
  );

  testWidgets('EnjoySegmentedControl invokes onKindChanged callback', (
    tester,
  ) async {
    final apiKey = TextEditingController();
    final region = TextEditingController();
    SpeechByokKind? changed;
    await _pump(
      tester,
      SpeechByokForm(
        mode: SpeechByokFormMode.speech,
        apiKeyController: apiKey,
        regionController: region,
        hasExistingKey: false,
        kind: SpeechByokKind.openAiCompatible,
        onKindChanged: (k) => changed = k,
      ),
    );

    await tester.tap(find.text('Azure Speech'));
    await tester.pump();
    expect(changed, SpeechByokKind.azureSpeech);
  });

  testWidgets(
    'speech mode without baseUrl/model controllers skips those TextFields',
    (tester) async {
      final apiKey = TextEditingController();
      final region = TextEditingController();
      await _pump(
        tester,
        SpeechByokForm(
          mode: SpeechByokFormMode.speech,
          apiKeyController: apiKey,
          regionController: region,
          hasExistingKey: false,
          kind: SpeechByokKind.openAiCompatible,
        ),
      );

      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Base URL'), findsNothing);
      expect(find.text('Whisper model'), findsNothing);
    },
  );

  testWidgets(
    'openAiKindLabel and modelLabelText/modelHintText override Whisper labels for TTS',
    (tester) async {
      final apiKey = TextEditingController();
      final region = TextEditingController();
      final baseUrl = TextEditingController();
      final model = TextEditingController();
      await _pump(
        tester,
        SpeechByokForm(
          mode: SpeechByokFormMode.speech,
          apiKeyController: apiKey,
          regionController: region,
          hasExistingKey: false,
          kind: SpeechByokKind.openAiCompatible,
          baseUrlController: baseUrl,
          modelController: model,
          openAiKindLabel: 'OpenAI TTS',
          modelLabelText: 'TTS model',
          modelHintText: 'tts-1',
        ),
      );

      expect(find.text('OpenAI TTS'), findsOneWidget);
      expect(find.text('OpenAI Whisper'), findsNothing);
      expect(find.text('TTS model'), findsOneWidget);
      expect(find.text('tts-1'), findsOneWidget);
      expect(find.text('Whisper model'), findsNothing);
    },
  );

  testWidgets('renders Vendor label for speech mode', (tester) async {
    final apiKey = TextEditingController();
    final region = TextEditingController();
    await _pump(
      tester,
      SpeechByokForm(
        mode: SpeechByokFormMode.speech,
        apiKeyController: apiKey,
        regionController: region,
        hasExistingKey: false,
      ),
    );

    expect(find.text('Vendor'), findsOneWidget);
  });
}
