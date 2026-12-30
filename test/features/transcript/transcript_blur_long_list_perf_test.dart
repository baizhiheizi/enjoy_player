import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/transcript/application/transcript_blur_mode_provider.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_blur_text.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_line_tile.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/transcript_settings_overrides.dart';

class _BlurMode extends TranscriptBlurMode {
  _BlurMode(this._initial);
  final bool _initial;

  @override
  bool build() => _initial;
}

void main() {
  testWidgets(
    'blur on: 10k-line transcript scrolls without errors and applies blur to '
    'viewport-visible tiles',
    (tester) async {
      const lineCount = 10000;
      final lines = List.generate(
        lineCount,
        (i) => TranscriptLine(
          text: 'Line $i — quick brown fox jumps over the lazy dog',
          startMs: i * 1000,
          durationMs: 1000,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            transcriptBlurModeProvider.overrideWith(() => _BlurMode(true)),
            ...transcriptWordPracticeOffOverrides(),
          ],
          child: MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: ListView.builder(
                itemCount: lines.length,
                itemBuilder: (context, i) => TranscriptLineTile(
                  line: lines[i],
                  mediaId: 'm1',
                  secondaryText: null,
                  isActive: false,
                  inEcho: false,
                  groupedInEcho: false,
                  selectable: false,
                  onTap: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(TranscriptBlurText), findsWidgets);
      final first = tester
          .widgetList<TranscriptBlurText>(find.byType(TranscriptBlurText))
          .first;
      expect(first.revealed, isFalse);

      await tester.fling(find.byType(ListView), const Offset(0, -4000), 8000);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('blur bars match Wrap geometry via single CustomPaint', (
    tester,
  ) async {
    const words = 'Quick brown fox jumps over the lazy dog again and again';
    const fontSize = 16.0;
    final widths = shapeWidthsFor(words, fontSize, FontWeight.w400);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          transcriptBlurModeProvider.overrideWith(() => _BlurMode(true)),
          ...transcriptWordPracticeOffOverrides(),
        ],
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(
                  width: 240,
                  child: TranscriptBlurText(
                    key: ValueKey('blur-custom-paint'),
                    revealed: false,
                    shapeWords: words,
                    shapeFontSize: fontSize,
                    child: SizedBox.shrink(),
                  ),
                ),
                SizedBox(
                  width: 240,
                  child: Padding(
                    key: const ValueKey('blur-wrap-ref'),
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Wrap(
                      spacing: fontSize * 0.3,
                      runSpacing: 10,
                      children: [
                        for (final width in widths)
                          Container(
                            height: fontSize * 0.62,
                            width: width,
                            decoration: BoxDecoration(
                              color: Colors.grey,
                              borderRadius: BorderRadius.circular(
                                fontSize * 0.2,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final customSize = tester.getSize(
      find.byKey(const ValueKey('blur-custom-paint')),
    );
    final wrapSize = tester.getSize(
      find.byKey(const ValueKey('blur-wrap-ref')),
    );
    expect(customSize.height, moreOrLessEquals(wrapSize.height, epsilon: 0.01));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('blur-custom-paint')),
        matching: find.byType(CustomPaint),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('blur-custom-paint')),
        matching: find.byType(Container),
      ),
      findsNothing,
    );
  });

  test(
    'shapeWidthsFor caches 3500+ unique lines without thrashing and keeps monotonic Latin/CJK estimates',
    () {
      shapeWidthCache.clear();
      const fontSize = 16.0;
      for (var i = 0; i < 3500; i++) {
        shapeWidthsFor('Cue $i sample text', fontSize, FontWeight.w400);
      }
      final first = shapeWidthsFor(
        'Cue 0 sample text',
        fontSize,
        FontWeight.w400,
      );
      expect(shapeWidthCache.size, 3500);
      expect(
        identical(
          first,
          shapeWidthsFor('Cue 0 sample text', fontSize, FontWeight.w400),
        ),
        isTrue,
      );

      final narrow = shapeWidthsFor('ill', fontSize, FontWeight.w400).single;
      final wide = shapeWidthsFor('WWW', fontSize, FontWeight.w400).single;
      final cjk = shapeWidthsFor('你好世界', fontSize, FontWeight.w400).single;
      expect(narrow, greaterThanOrEqualTo(fontSize * 0.5));
      expect(wide, greaterThan(narrow));
      expect(cjk, greaterThan(wide));
      expect(cjk, lessThanOrEqualTo(fontSize * 6.0));
    },
  );
}
