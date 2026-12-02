import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/core/theme/widgets/enjoy_dropdown_field.dart';
import 'package:enjoy_player/features/craft/domain/tts_voice_catalog.dart';
import 'package:enjoy_player/features/craft/presentation/voice_picker.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';

void main() {
  testWidgets(
    'VoicePicker does not assert when selectedVoice is for another language',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: VoicePicker(
              language: 'en-US',
              selectedVoice: 'zh-CN-XiaoxiaoNeural',
              onChanged: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(EnjoyDropdownField<String>), findsOneWidget);
    },
  );

  testWidgets(
    'VoicePicker lists OpenAI voices and ignores stale Azure selection',
    (tester) async {
      String? picked;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: VoicePicker(
              language: 'nb-NO',
              selectedVoice: 'en-US-JennyNeural',
              catalog: const TtsVoiceCatalog.openAi(),
              onChanged: (v) => picked = v,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Alloy'), findsOneWidget);

      await tester.tap(find.byType(EnjoyDropdownField<String>));
      await tester.pumpAndSettle();

      expect(find.text('Nova'), findsOneWidget);
      expect(find.text('Marin'), findsNothing);

      await tester.tap(find.text('Nova').last);
      await tester.pumpAndSettle();
      expect(picked, 'nova');
    },
  );

  testWidgets(
    'VoicePicker includes gpt-4o-mini-tts voices when extended OpenAI catalog is active',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: VoicePicker(
              language: 'en-US',
              selectedVoice: 'marin',
              catalog: const TtsVoiceCatalog.openAi(
                includeExtendedOpenAiVoices: true,
              ),
              onChanged: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Marin'), findsOneWidget);
    },
  );
}
