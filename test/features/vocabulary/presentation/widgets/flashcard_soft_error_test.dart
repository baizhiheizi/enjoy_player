import 'dart:math' as math;

import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/vocabulary/presentation/widgets/flashcard_soft_error.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

double _contrastRatio(Color fg, Color bg) {
  final l1 = fg.computeLuminance();
  final l2 = bg.computeLuminance();
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  testWidgets('renders the message text inside a DecoratedBox', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: FlashcardSoftError(message: 'Tap to reveal answer'),
        ),
      ),
    );

    expect(find.text('Tap to reveal answer'), findsOneWidget);
    expect(find.byType(DecoratedBox), findsWidgets);
  });

  testWidgets('truncates long messages instead of overflowing', (tester) async {
    final longMessage = 'Very long error: ' * 30;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: FlashcardSoftError(message: longMessage)),
      ),
    );

    expect(find.byType(Text), findsOneWidget);
    final text = tester.widget<Text>(find.byType(Text));
    expect(text.data, longMessage);
  });

  testWidgets('maintains >= 6.4:1 contrast in both light and dark themes', (
    tester,
  ) async {
    for (final brightness in Brightness.values) {
      final theme = buildAppTheme(brightness);
      final tokens = theme.extension<EnjoyThemeTokens>()!;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(body: FlashcardSoftError(message: 'Error!')),
        ),
      );
      await tester.pumpAndSettle();

      final text = tester.widget<Text>(find.text('Error!'));
      final box = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byType(FlashcardSoftError),
          matching: find.byType(DecoratedBox),
        ),
      );
      final bg = (box.decoration as ShapeDecoration).color!;
      final fg = text.style!.color!;
      expect(fg, tokens.danger);
      expect(
        _contrastRatio(fg, bg),
        greaterThanOrEqualTo(6.4),
        reason: 'brightness=$brightness',
      );
    }
  });

  testWidgets('isNotice uses neutral sunk surface with ink2 text', (
    tester,
  ) async {
    final theme = buildAppTheme(Brightness.light);
    final tokens = theme.extension<EnjoyThemeTokens>()!;
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: const Scaffold(
          body: FlashcardSoftError(message: 'Credits used up', isNotice: true),
        ),
      ),
    );

    final text = tester.widget<Text>(find.text('Credits used up'));
    final box = tester.widget<DecoratedBox>(
      find.descendant(
        of: find.byType(FlashcardSoftError),
        matching: find.byType(DecoratedBox),
      ),
    );
    expect((box.decoration as ShapeDecoration).color, tokens.sunk);
    expect(text.style?.color, tokens.ink2);
  });

  testWidgets('respects custom message on rebuild', (tester) async {
    Widget build(String message) => MaterialApp(
      home: Scaffold(body: FlashcardSoftError(message: message)),
    );

    await tester.pumpWidget(build('First message'));
    expect(find.text('First message'), findsOneWidget);

    await tester.pumpWidget(build('Second message'));
    expect(find.text('Second message'), findsOneWidget);
    expect(find.text('First message'), findsNothing);
  });
}
