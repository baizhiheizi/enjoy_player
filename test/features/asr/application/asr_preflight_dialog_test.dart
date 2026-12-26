import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_long_form_constants.dart';
import 'package:enjoy_player/features/asr/presentation/asr_long_media_dialog.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

ThemeData _theme() {
  final scheme = ColorScheme.fromSeed(seedColor: Colors.teal);
  return ThemeData(
    colorScheme: scheme,
    extensions: [EnjoyThemeTokens.build(scheme)],
  );
}

void main() {
  testWidgets(
    'showAsrPreflightDialog displays ETA and credits for short clips',
    (tester) async {
      bool? confirmed;
      await tester.pumpWidget(
        MaterialApp(
          theme: _theme(),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                confirmed = await showAsrPreflightDialog(
                  context,
                  mediaDurationSeconds: 120,
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('Generate AI transcript?'), findsOneWidget);
      expect(find.textContaining('~30s'), findsOneWidget);
      expect(find.textContaining('1280'), findsOneWidget);

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(confirmed, isTrue);
    },
  );

  testWidgets('showAsrPreflightDialog keeps long-media title at >= 900s', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: _theme(),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              await showAsrPreflightDialog(
                context,
                mediaDurationSeconds: kLongFormMinDurationSeconds,
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('This may take a while'), findsOneWidget);
    expect(find.textContaining('~2 min'), findsOneWidget);
    expect(find.textContaining('9600'), findsOneWidget);
  });
}
