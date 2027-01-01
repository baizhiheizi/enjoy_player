import 'dart:async';

import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_long_form_constants.dart';
import 'package:enjoy_player/features/asr/presentation/asr_long_media_dialog.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'showAsrPreflightDialog merges language, ETA, formatted credits, and balance in one dialog',
    (tester) async {
      AsrPreflightSelection? result;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(Brightness.light),
          locale: const Locale('en'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showAsrPreflightDialog(
                  context,
                  mediaDurationSeconds: 120,
                  initialLanguage: 'en-US',
                  remainingCredits: 5000,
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
      expect(find.text('~30s'), findsOneWidget);
      expect(find.text('1,280'), findsOneWidget);
      expect(find.text('Current balance: 5,000 credits'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('asr-language-dropdown')),
        findsOneWidget,
      );
      expect(find.text('Generate transcript'), findsOneWidget);

      await tester.tap(find.text('Generate transcript'));
      await tester.pumpAndSettle();
      expect(result, isNotNull);
      expect(result!.autoDetect, isFalse);
      expect(result!.language, 'en-US');
    },
  );

  testWidgets(
    'showAsrPreflightDialog shows long-media title, warning balance color, and zh localization',
    (tester) async {
      AsrPreflightSelection? result;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(Brightness.dark),
          locale: const Locale('zh'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showAsrPreflightDialog(
                  context,
                  mediaDurationSeconds: kLongFormMinDurationSeconds,
                  initialLanguage: 'und',
                  remainingCredits: 1200,
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('这可能需要一些时间'), findsOneWidget);
      expect(find.text('9,600'), findsOneWidget);
      expect(find.text('当前余额：1,200 积分'), findsOneWidget);
      expect(find.textContaining('Credits'), findsNothing);
      expect(find.text('开始生成字幕'), findsOneWidget);

      final ctx = tester.element(find.text('当前余额：1,200 积分'));
      final balanceText = tester.widget<Text>(find.text('当前余额：1,200 积分'));
      expect(balanceText.style?.color, EnjoyThemeTokens.of(ctx).scoreWarn);

      await tester.tap(find.text('开始生成字幕'));
      await tester.pumpAndSettle();
      expect(result, isNotNull);
      expect(result!.autoDetect, isTrue);
      expect(result!.language, isNull);
    },
  );

  testWidgets('showAsrPreflightDialog fits 360px phones without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.light),
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () {
              unawaited(
                showAsrPreflightDialog(
                  context,
                  mediaDurationSeconds: 120,
                  initialLanguage: 'en-US',
                  remainingCredits: 5000,
                ),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final dialogRect = tester.getRect(find.byType(AlertDialog));
    expect(dialogRect.width, lessThanOrEqualTo(360));
    final scrollRect = tester.getRect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(SingleChildScrollView),
      ),
    );
    expect(scrollRect.width, lessThanOrEqualTo(264));
  });
}
