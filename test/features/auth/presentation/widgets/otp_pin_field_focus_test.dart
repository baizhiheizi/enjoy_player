import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/otp_pin_field.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('OtpPinField updates active cell border when focus changes', (
    tester,
  ) async {
    final theme = buildAppTheme(Brightness.dark);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(
          body: Padding(
            padding: EdgeInsets.all(24),
            child: OtpPinField(length: 6),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Border firstCellBorder() {
      final cell = tester.widget<AnimatedContainer>(
        find
            .descendant(
              of: find.byType(OtpPinField),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );
      return (cell.decoration! as BoxDecoration).border! as Border;
    }

    expect(firstCellBorder().top.color, isNot(theme.colorScheme.primary));
    expect(
      find.descendant(
        of: find.byType(OtpPinField),
        matching: find.byType(Opacity),
      ),
      findsNothing,
    );

    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(firstCellBorder().top.color, theme.colorScheme.primary);
    expect(firstCellBorder().top.width, 2);

    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(firstCellBorder().top.color, isNot(theme.colorScheme.primary));
  });
}
