import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_dropdown_field.dart';
import 'package:enjoy_player/features/ai/domain/llm_api_spec.dart';
import 'package:enjoy_player/features/ai/presentation/settings/widgets/llm_byok_form.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'LlmByokForm shows protocol dropdown and base URL for all specs',
    (tester) async {
      final baseUrl = TextEditingController();
      final apiKey = TextEditingController();
      final model = TextEditingController();
      addTearDown(baseUrl.dispose);
      addTearDown(apiKey.dispose);
      addTearDown(model.dispose);

      Future<void> pumpForm(LlmApiSpec spec) async {
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SingleChildScrollView(
                child: LlmByokForm(
                  apiSpec: spec,
                  baseUrlController: baseUrl,
                  apiKeyController: apiKey,
                  modelController: model,
                  hasExistingKey: false,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      for (final spec in LlmApiSpec.values) {
        await pumpForm(spec);
        expect(find.byType(EnjoyDropdownField<LlmApiSpec>), findsOneWidget);
        expect(find.byType(SegmentedButton<LlmApiSpec>), findsNothing);
        expect(find.byKey(const Key('llm_byok_base_url')), findsOneWidget);
      }
    },
  );

  testWidgets('fetched models dropdown updates live when selecting a model', (
    tester,
  ) async {
    final baseUrl = TextEditingController(text: 'https://api.openai.com/v1');
    final apiKey = TextEditingController();
    final model = TextEditingController();
    addTearDown(baseUrl.dispose);
    addTearDown(apiKey.dispose);
    addTearDown(model.dispose);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: LlmByokForm(
              apiSpec: LlmApiSpec.openAiCompatible,
              baseUrlController: baseUrl,
              apiKeyController: apiKey,
              modelController: model,
              hasExistingKey: true,
              onFetchModels: ({required baseUrl, required apiKey}) async =>
                  const ['gpt-4o', 'gpt-4o-mini'],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Fetch models'));
    await tester.pumpAndSettle();

    expect(find.byType(EnjoyDropdownField<String>), findsOneWidget);
    expect(find.text('Select a model'), findsOneWidget);

    await tester.tap(find.text('Select a model'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('gpt-4o-mini').last);
    await tester.pumpAndSettle();

    expect(model.text, 'gpt-4o-mini');
    expect(
      tester
          .widget<EnjoyDropdownField<String>>(
            find.byType(EnjoyDropdownField<String>),
          )
          .value,
      'gpt-4o-mini',
    );
  });

  testWidgets('preset pills expand to >= 44px touch target on phones', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final baseUrl = TextEditingController();
    final apiKey = TextEditingController();
    final model = TextEditingController();
    addTearDown(baseUrl.dispose);
    addTearDown(apiKey.dispose);
    addTearDown(model.dispose);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: LlmByokForm(
              apiSpec: LlmApiSpec.openAiCompatible,
              baseUrlController: baseUrl,
              apiKeyController: apiKey,
              modelController: model,
              hasExistingKey: false,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final pillFinder = find.ancestor(
      of: find.text('OpenAI'),
      matching: find.byType(EnjoyPressable),
    );
    expect(pillFinder, findsOneWidget);
    expect(tester.getSize(pillFinder).height, greaterThanOrEqualTo(44));
  });

  testWidgets(
    'discards late fetchModels response when preset changes mid-flight',
    (tester) async {
      final baseUrl = TextEditingController(text: 'https://api.openai.com/v1');
      final apiKey = TextEditingController();
      final model = TextEditingController(text: 'gpt-4o-mini');
      addTearDown(baseUrl.dispose);
      addTearDown(apiKey.dispose);
      addTearDown(model.dispose);

      final gate = Completer<List<String>>();
      var spec = LlmApiSpec.openAiCompatible;
      String? presetId = 'openai';

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => SingleChildScrollView(
                child: LlmByokForm(
                  apiSpec: spec,
                  presetId: presetId,
                  baseUrlController: baseUrl,
                  apiKeyController: apiKey,
                  modelController: model,
                  hasExistingKey: true,
                  onFetchModels: ({required baseUrl, required apiKey}) =>
                      gate.future,
                  onPresetSelected: (preset) => setState(() {
                    spec = preset.apiSpec;
                    presetId = preset.id;
                    baseUrl.text = preset.baseUrl;
                    model.text = preset.model;
                  }),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Fetch models'));
      await tester.pump();

      await tester.tap(find.text('DeepSeek'));
      await tester.pump();

      gate.complete(const ['gpt-4o', 'gpt-4o-mini']);
      await tester.pumpAndSettle();

      expect(find.byType(EnjoyDropdownField<String>), findsNothing);
      expect(find.text('Select a model'), findsNothing);
      expect(baseUrl.text, 'https://api.deepseek.com/v1');
    },
  );

  testWidgets(
    'stacks Fetch models below model input on narrow widths and aligns cleanly with modelError when wide',
    (tester) async {
      final baseUrl = TextEditingController(text: 'https://api.openai.com/v1');
      final apiKey = TextEditingController();
      final model = TextEditingController();
      addTearDown(baseUrl.dispose);
      addTearDown(apiKey.dispose);
      addTearDown(model.dispose);

      Widget wrap(double availableWidth, {String? modelError}) => MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(
              width: availableWidth,
              child: LlmByokForm(
                apiSpec: LlmApiSpec.openAiCompatible,
                baseUrlController: baseUrl,
                apiKeyController: apiKey,
                modelController: model,
                hasExistingKey: true,
                availableWidth: availableWidth,
                modelError: modelError,
                onFetchModels: ({required baseUrl, required apiKey}) async =>
                    const [],
              ),
            ),
          ),
        ),
      );

      await tester.pumpWidget(wrap(288));
      await tester.pumpAndSettle();
      final narrowModelRect = tester.getRect(
        find.byKey(const Key('llm_byok_model')),
      );
      final narrowButtonRect = tester.getRect(find.text('Fetch models'));
      expect(
        narrowButtonRect.top,
        greaterThanOrEqualTo(narrowModelRect.bottom),
      );

      await tester.pumpWidget(wrap(500));
      await tester.pumpAndSettle();
      final wideModelCenter = tester
          .getRect(find.byKey(const Key('llm_byok_model')))
          .center
          .dy;
      final wideButtonCenter = tester
          .getRect(find.text('Fetch models'))
          .center
          .dy;
      expect((wideButtonCenter - wideModelCenter).abs(), lessThan(4));

      await tester.pumpWidget(wrap(500, modelError: 'Model is required.'));
      await tester.pumpAndSettle();
      final errorModelRect = tester.getRect(
        find.byKey(const Key('llm_byok_model')),
      );
      final errorButtonRect = tester.getRect(find.text('Fetch models'));
      final errorTextRect = tester.getRect(find.text('Model is required.'));
      expect(
        (errorButtonRect.center.dy - errorModelRect.center.dy).abs(),
        lessThan(4),
      );
      expect(errorTextRect.top, greaterThanOrEqualTo(errorModelRect.bottom));
      expect(errorTextRect.top, greaterThanOrEqualTo(errorButtonRect.bottom));
    },
  );
}
