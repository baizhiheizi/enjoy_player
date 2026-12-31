import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/colors.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('dark overlay uses the Duet paper for the nav bar', () {
    final style = enjoySystemUiOverlayStyle(Brightness.dark);
    expect(style.systemNavigationBarColor, AppColors.paperDark);
    expect(style.systemNavigationBarIconBrightness, Brightness.light);
    expect(style.statusBarIconBrightness, Brightness.light);
    expect(style.statusBarColor, Colors.transparent);
  });

  test('light overlay uses the Duet paper for the nav bar', () {
    final style = enjoySystemUiOverlayStyle(Brightness.light);
    expect(style.systemNavigationBarColor, AppColors.paperLight);
    expect(style.systemNavigationBarIconBrightness, Brightness.dark);
    expect(style.statusBarIconBrightness, Brightness.dark);
    expect(AppColors.paperLight, const Color(0xFFFFFFFF));
    expect(AppColors.paperDark, const Color(0xFF16191F));
  });

  testWidgets('AnnotatedRegion follows Theme brightness', (tester) async {
    late SystemUiOverlayStyle captured;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.light),
        home: Builder(
          builder: (context) {
            captured = enjoySystemUiOverlayStyle(Theme.of(context).brightness);
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: captured,
              child: const SizedBox.shrink(),
            );
          },
        ),
      ),
    );
    expect(captured.systemNavigationBarColor, AppColors.paperLight);
    expect(captured.systemNavigationBarIconBrightness, Brightness.dark);
  });
}
