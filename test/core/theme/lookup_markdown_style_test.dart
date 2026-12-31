import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/lookup_markdown_style.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUp(debugResetLookupMarkdownStyleCache);

  for (final brightness in Brightness.values) {
    testWidgets(
      'renders markdown blockquote, h1, code, and list without crashing '
      '(${brightness.name})',
      (tester) async {
        final theme = buildAppTheme(brightness);
        final tokens = theme.extension<EnjoyThemeTokens>()!;
        late MarkdownStyleSheet sheet;

        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  sheet = buildLookupMarkdownStyleSheet(context, tokens);
                  return MarkdownBody(
                    data:
                        '# Heading\n\n> Quoted line\n\n`code`\n\n- Bullet item',
                    styleSheet: sheet,
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final blockquote = sheet.blockquoteDecoration! as BoxDecoration;
        expect(blockquote.color, tokens.sunk);
        expect(blockquote.color, isNot(Colors.blue.shade100));
        expect(blockquote.border!.isUniform, isTrue);
        expect(blockquote.border!.top.color, tokens.line);
        expect(sheet.code?.fontWeight, FontWeight.w500);
        expect(sheet.h1Padding, isNotNull);
        expect(sheet.listIndent, 16);
        expect(find.text('Quoted line'), findsOneWidget);
        expect(find.text('Heading'), findsOneWidget);
        expect(find.text('code'), findsOneWidget);
        expect(find.text('Bullet item'), findsOneWidget);
      },
    );
  }
}
