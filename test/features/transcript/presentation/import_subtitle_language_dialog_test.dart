import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_dropdown_field.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_selection_controls.dart';
import 'package:enjoy_player/features/transcript/presentation/import_subtitle_language_dialog.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('AsrLanguageSelection', () {
    test('autoDetect() yields null language', () {
      expect(const AsrLanguageSelection.autoDetect().language, isNull);
    });

    test('explicit() yields the provided language', () {
      expect(const AsrLanguageSelection.explicit('en-US').language, 'en-US');
    });
  });

  Widget buildHost({String initialLanguage = 'en-US'}) {
    return MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (ctx) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => showImportSubtitleLanguageDialog(
                ctx,
                initialLanguage: initialLanguage,
              ),
              child: const Text('open-subtitle'),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('showImportSubtitleLanguageDialog opens with language picker', (
    tester,
  ) async {
    await tester.pumpWidget(buildHost());
    await tester.tap(find.text('open-subtitle'));
    await tester.pumpAndSettle();

    expect(find.byType(EnjoyDropdownField<String>), findsOneWidget);
    expect(find.text('English (US)'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('OK'), findsOneWidget);
  });

  testWidgets('showImportSubtitleLanguageDialog disables OK when blank', (
    tester,
  ) async {
    await tester.pumpWidget(buildHost(initialLanguage: ''));
    await tester.tap(find.text('open-subtitle'));
    await tester.pumpAndSettle();

    final okButton = tester.widget<EnjoyButton>(
      find.ancestor(of: find.text('OK'), matching: find.byType(EnjoyButton)),
    );
    expect(okButton.onPressed, isNull);
  });

  testWidgets('showImportSubtitleLanguageDialog Cancel dismisses the dialog', (
    tester,
  ) async {
    await tester.pumpWidget(buildHost());
    await tester.tap(find.text('open-subtitle'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Cancel'), findsNothing);
  });

  testWidgets('showImportSubtitleLanguageDialog selects and returns language', (
    tester,
  ) async {
    String? result;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  result = await showImportSubtitleLanguageDialog(
                    ctx,
                    initialLanguage: 'en-US',
                  );
                },
                child: const Text('open-subtitle'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open-subtitle'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('English (US)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Japanese').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(find.text('OK'), findsNothing);
    expect(result, 'ja-JP');
  });

  Widget buildAsrHost({String initialLanguage = 'en-US'}) {
    return MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (ctx) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () =>
                  showAsrLanguageDialog(ctx, initialLanguage: initialLanguage),
              child: const Text('open-asr'),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('showAsrLanguageDialog opens with auto-detect checkbox', (
    tester,
  ) async {
    await tester.pumpWidget(buildAsrHost());
    await tester.tap(find.text('open-asr'));
    await tester.pumpAndSettle();

    expect(find.byType(EnjoyCheckbox), findsOneWidget);
    expect(find.byType(EnjoyDropdownField<String>), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('OK'), findsOneWidget);
  });

  testWidgets('showAsrLanguageDialog Cancel dismisses', (tester) async {
    await tester.pumpWidget(buildAsrHost());
    await tester.tap(find.text('open-asr'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Cancel'), findsNothing);
  });

  testWidgets(
    'showAsrLanguageDialog toggle checkbox disables language picker',
    (tester) async {
      await tester.pumpWidget(buildAsrHost());
      await tester.tap(find.text('open-asr'));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(EnjoyCheckbox));
      await tester.pumpAndSettle();

      final dropdown = tester.widget<EnjoyDropdownField<String>>(
        find.byType(EnjoyDropdownField<String>),
      );
      expect(dropdown.enabled, isFalse);
    },
  );

  testWidgets(
    'showAsrLanguageDialog disables OK when language empty + auto-detect off',
    (tester) async {
      await tester.pumpWidget(buildAsrHost(initialLanguage: ''));
      await tester.tap(find.text('open-asr'));
      await tester.pumpAndSettle();

      final okButton = tester.widget<EnjoyButton>(
        find.ancestor(of: find.text('OK'), matching: find.byType(EnjoyButton)),
      );
      expect(okButton.onPressed, isNull);
    },
  );
}
