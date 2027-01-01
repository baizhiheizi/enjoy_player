import 'dart:async';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/data/subtitle/subtitle_encoding.dart';
import 'package:enjoy_player/domain/subtitle/bilingual_subtitle_splitter.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/transcript/presentation/import_subtitle_preview_dialog.dart';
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
  const cues = [
    TranscriptLine(text: 'Hello world\n你好世界', startMs: 1000, durationMs: 2000),
    TranscriptLine(text: 'Please wait\n请等一下', startMs: 3500, durationMs: 2000),
  ];

  testWidgets('previews bilingual split, swaps tracks, and returns plan', (
    tester,
  ) async {
    SubtitleImportPlan? result;
    final split = splitBilingualLines(
      cues,
      learningLanguage: 'en',
      nativeLanguage: 'zh',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: _theme(),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await showImportSubtitlePreviewDialog(
                context,
                fileName: 'bilingual.ass',
                encoding: SubtitleEncoding.gb18030,
                singleTrackLines: cues,
                split: split,
                initialPrimaryLanguage: 'en',
                initialSecondaryLanguage: 'zh',
              );
            },
            child: const Text('preview'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('preview'));
    await tester.pumpAndSettle();

    expect(find.text('Preview bilingual subtitles'), findsOneWidget);
    expect(find.textContaining('GB18030'), findsOneWidget);
    expect(find.textContaining('Practice: Hello world'), findsOneWidget);
    expect(find.textContaining('Translation: 你好世界'), findsOneWidget);

    await tester.tap(find.text('Swap tracks'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Practice: 你好世界'), findsOneWidget);
    expect(find.textContaining('Translation: Hello world'), findsOneWidget);

    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.splitBilingual, isTrue);
    expect(result!.primaryLanguage, 'zh');
    expect(result!.secondaryLanguage, 'en');
    expect(result!.primaryLines.first.text, '你好世界');
    expect(result!.secondaryLines.first.text, 'Hello world');
  });

  testWidgets('keeps single track when toggled off', (tester) async {
    SubtitleImportPlan? result;
    final split = splitBilingualLines(cues);

    await tester.pumpWidget(
      MaterialApp(
        theme: _theme(),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await showImportSubtitlePreviewDialog(
                context,
                fileName: 'bilingual.srt',
                encoding: SubtitleEncoding.utf8,
                singleTrackLines: cues,
                split: split,
                initialPrimaryLanguage: 'en',
                initialSecondaryLanguage: 'zh',
              );
            },
            child: const Text('preview'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('preview'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Keep as single track'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.splitBilingual, isFalse);
    expect(result!.primaryLines, cues);
    expect(result!.secondaryLines, isEmpty);
  });

  testWidgets(
    'uses borderless Duet sample cards and disables confirm when primary language is empty',
    (tester) async {
      final split = splitBilingualLines(
        cues,
        learningLanguage: 'en',
        nativeLanguage: 'zh',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: _theme(),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () {
                unawaited(
                  showImportSubtitlePreviewDialog(
                    context,
                    fileName: 'bilingual.ass',
                    encoding: SubtitleEncoding.utf8,
                    singleTrackLines: cues,
                    split: split,
                    initialPrimaryLanguage: '',
                    initialSecondaryLanguage: 'zh',
                  ),
                );
              },
              child: const Text('preview'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('preview'));
      await tester.pumpAndSettle();

      final sampleContainer = tester.widget<Container>(
        find
            .ancestor(
              of: find.textContaining('Practice: Hello world'),
              matching: find.byType(Container),
            )
            .first,
      );
      expect(sampleContainer.decoration, isA<ShapeDecoration>());
      final deco = sampleContainer.decoration! as ShapeDecoration;
      expect(deco.shape, isA<RoundedSuperellipseBorder>());
      expect((deco.shape as RoundedSuperellipseBorder).side, BorderSide.none);

      final okButton = find.widgetWithText(EnjoyButton, 'OK');
      expect(okButton, findsOneWidget);
      expect(tester.widget<EnjoyButton>(okButton).onPressed, isNull);
      await tester.tap(okButton);
      await tester.pumpAndSettle();
      expect(find.text('Preview bilingual subtitles'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'en');
      await tester.pumpAndSettle();
      expect(tester.widget<EnjoyButton>(okButton).onPressed, isNotNull);
      await tester.tap(okButton);
      await tester.pumpAndSettle();
      expect(find.text('Preview bilingual subtitles'), findsNothing);
    },
  );
}
