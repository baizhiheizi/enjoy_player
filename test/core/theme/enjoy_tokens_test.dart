import 'package:enjoy_player/core/theme/colors.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/transcript_typography_tokens.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('EnjoyThemeTokens.build', () {
    test('produces expected defaults from a dark ColorScheme', () {
      const scheme = ColorScheme.dark();
      final tokens = EnjoyThemeTokens.build(scheme);

      expect(tokens.space4, 4);
      expect(tokens.space8, 8);
      expect(tokens.space12, 12);
      expect(tokens.space16, 16);
      expect(tokens.space20, 20);
      expect(tokens.space24, 24);
      expect(tokens.space32, 32);
      expect(tokens.space40, 40);

      expect(tokens.radiusSm, 8);
      expect(tokens.radiusMd, 12);
      expect(tokens.radiusLg, 16);
      expect(tokens.radiusXl, 22);
      expect(tokens.radiusFull, 999);
      expect(tokens.radiusXs, 6);
      expect(tokens.radius2xl, 30);

      expect(tokens.breakpointCompact, 600);
      expect(tokens.breakpointRail, 900);

      expect(tokens.motionFast, const Duration(milliseconds: 160));
      expect(tokens.motionStandard, const Duration(milliseconds: 280));
      expect(tokens.motionMedium, const Duration(milliseconds: 220));

      expect(tokens.echoActive, AppColors.youDark);
      expect(tokens.scoreGood, AppColors.scoreGoodDark);
      expect(tokens.scoreWarn, AppColors.scoreWarnDark);
      expect(tokens.scoreBad, AppColors.dangerDark);
      expect(tokens.scoreGoodContainer, AppColors.scoreGoodContainer);
      expect(tokens.scoreWarnContainer, AppColors.scoreWarnContainer);
      expect(tokens.scoreBadContainer, AppColors.scoreBadContainer);
      expect(tokens.ccBadge, scheme.primary);
      expect(tokens.hubMaxWidth, 840);
      expect(tokens.pageGutterCompact, 16);
      expect(tokens.pageGutter, 40);
      expect(tokens.sidebarWidth, 244);
      expect(tokens.bottomNavHeight, 64);
      expect(tokens.modalMaxWidth, 400);
      expect(tokens.modalMaxWidthLarge, 560);
      expect(tokens.focusRingWidth, 2);
      expect(tokens.fill, AppColors.sunkDark);
      expect(tokens.logoStart, AppColors.logoStart);
      expect(tokens.logoEnd, AppColors.logoEnd);
      expect(tokens.controlHeightSm, 32);
      expect(tokens.controlHeight, 40);
      expect(tokens.controlHeightLg, 50);
      expect(tokens.shadowLift, isNotEmpty);
      expect(tokens.shadowFloat, isNotEmpty);
      expect(tokens.logo.colors, [AppColors.logoStart, AppColors.logoEnd]);
    });

    test('light palette uses porcelain inks and paper surfaces', () {
      const scheme = ColorScheme.light();
      final tokens = EnjoyThemeTokens.build(scheme);

      expect(tokens.brandInk, AppColors.brandInkLight);
      expect(tokens.originalInk, AppColors.originalInkLight);
      expect(tokens.youInk, AppColors.youInkLight);
      expect(tokens.scoreGood, AppColors.scoreGoodLight);
      expect(tokens.ground, AppColors.groundLight);
      expect(tokens.paper, AppColors.paperLight);
      expect(tokens.line, AppColors.lineLight);
      expect(tokens.radiusSm, 8);
    });
  });

  group('EnjoyThemeTokens.of', () {
    testWidgets('returns extension when registered in theme', (tester) async {
      const scheme = ColorScheme.dark();
      final tokens = EnjoyThemeTokens.build(scheme);
      late EnjoyThemeTokens resolved;

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(colorScheme: scheme, extensions: [tokens]),
          home: Builder(
            builder: (context) {
              resolved = EnjoyThemeTokens.of(context);
              return const SizedBox();
            },
          ),
        ),
      );

      expect(resolved.space4, tokens.space4);
      expect(resolved.radiusMd, tokens.radiusMd);
    });

    testWidgets('falls back to build when no extension registered', (
      tester,
    ) async {
      const scheme = ColorScheme.dark();
      late EnjoyThemeTokens resolved;

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(colorScheme: scheme),
          home: Builder(
            builder: (context) {
              resolved = EnjoyThemeTokens.of(context);
              return const SizedBox();
            },
          ),
        ),
      );

      expect(resolved.space4, 4);
      expect(resolved.ccBadge, scheme.primary);
    });
  });

  group('EnjoyThemeTokens.copyWith', () {
    test('returns identical values when no overrides given', () {
      final tokens = EnjoyThemeTokens.build(const ColorScheme.dark());
      final copy = tokens.copyWith();

      expect(copy.space4, tokens.space4);
      expect(copy.radiusSm, tokens.radiusSm);
      expect(copy.motionFast, tokens.motionFast);
      expect(copy.echoActive, tokens.echoActive);
      expect(copy.focusRingWidth, tokens.focusRingWidth);
    });

    test('overrides selected fields and preserves the rest', () {
      final tokens = EnjoyThemeTokens.build(const ColorScheme.dark());
      final copy = tokens.copyWith(
        space4: 100,
        radiusSm: 42,
        motionFast: const Duration(milliseconds: 999),
        echoActive: const Color(0xFF112233),
        bottomNavHeight: 200,
        modalMaxWidth: 500,
        modalMaxWidthLarge: 700,
        focusRingWidth: 5,
        hubMaxWidth: 900,
        pageGutterCompact: 32,
        pageGutter: 48,
        sidebarWidth: 300,
        scoreGood: const Color(0xFF119955),
        scoreWarn: const Color(0xFF996611),
        scoreBad: const Color(0xFF991122),
        scoreGoodContainer: const Color(0x33119955),
        scoreWarnContainer: const Color(0x33996611),
        scoreBadContainer: const Color(0x33991122),
        ccBadge: const Color(0xFF778899),
        space8: 18,
        space12: 22,
        space16: 26,
        space20: 30,
        space24: 34,
        space32: 42,
        space40: 50,
        radiusMd: 14,
        radiusLg: 18,
        radiusXl: 22,
        radiusFull: 1000,
        breakpointCompact: 700,
        breakpointRail: 1000,
        motionStandard: const Duration(milliseconds: 300),
        motionMedium: const Duration(milliseconds: 250),
      );

      expect(copy.space4, 100);
      expect(copy.radiusSm, 42);
      expect(copy.motionFast, const Duration(milliseconds: 999));
      expect(copy.echoActive, const Color(0xFF112233));
      expect(copy.bottomNavHeight, 200);
      expect(copy.modalMaxWidth, 500);
      expect(copy.modalMaxWidthLarge, 700);
      expect(copy.focusRingWidth, 5);
      expect(copy.hubMaxWidth, 900);
      expect(copy.pageGutterCompact, 32);
      expect(copy.pageGutter, 48);
      expect(copy.sidebarWidth, 300);
      expect(copy.scoreGood, const Color(0xFF119955));
      expect(copy.scoreWarn, const Color(0xFF996611));
      expect(copy.scoreBad, const Color(0xFF991122));
      expect(copy.scoreGoodContainer, const Color(0x33119955));
      expect(copy.scoreWarnContainer, const Color(0x33996611));
      expect(copy.scoreBadContainer, const Color(0x33991122));
      expect(copy.ccBadge, const Color(0xFF778899));
      expect(copy.space8, 18);
      expect(copy.space12, 22);
      expect(copy.space16, 26);
      expect(copy.space20, 30);
      expect(copy.space24, 34);
      expect(copy.space32, 42);
      expect(copy.space40, 50);
      expect(copy.radiusMd, 14);
      expect(copy.radiusLg, 18);
      expect(copy.radiusXl, 22);
      expect(copy.radiusFull, 1000);
      expect(copy.breakpointCompact, 700);
      expect(copy.breakpointRail, 1000);
      expect(copy.motionStandard, const Duration(milliseconds: 300));
      expect(copy.motionMedium, const Duration(milliseconds: 250));
    });
  });

  group('EnjoyThemeTokens.lerp', () {
    late EnjoyThemeTokens a;
    late EnjoyThemeTokens b;

    setUp(() {
      a = EnjoyThemeTokens.build(const ColorScheme.dark());
      b = a.copyWith(
        space4: 8,
        space8: 16,
        space12: 24,
        space16: 32,
        space20: 40,
        space24: 48,
        space32: 64,
        space40: 80,
        radiusSm: 16,
        radiusMd: 24,
        radiusLg: 32,
        radiusXl: 40,
        radiusFull: 1998,
        breakpointCompact: 1200,
        breakpointRail: 1800,
        motionFast: const Duration(milliseconds: 360),
        motionStandard: const Duration(milliseconds: 520),
        motionMedium: const Duration(milliseconds: 440),
        echoActive: const Color(0xFF0000FF),
        scoreGood: const Color(0xFF00EE88),
        scoreWarn: const Color(0xFFEEAA00),
        scoreBad: const Color(0xFFEE2233),
        scoreGoodContainer: const Color(0x4000EE88),
        scoreWarnContainer: const Color(0x40EEAA00),
        scoreBadContainer: const Color(0x40EE2233),
        ccBadge: const Color(0xFFFF0000),
        hubMaxWidth: 1680,
        pageGutterCompact: 32,
        pageGutter: 48,
        sidebarWidth: 496,
        bottomNavHeight: 136,
        modalMaxWidth: 800,
        modalMaxWidthLarge: 1120,
        focusRingWidth: 4,
      );
    });

    test('t=0 returns this', () {
      final result = a.lerp(b, 0);
      expect(identical(result, a), isTrue);
    });

    test('t=1 returns other', () {
      final result = a.lerp(b, 1);
      expect(identical(result, b), isTrue);
    });

    test('returns this when other is not EnjoyThemeTokens', () {
      final result = a.lerp(null, 0.5);
      expect(identical(result, a), isTrue);
    });

    test('t=0.5 produces correct midpoint for doubles', () {
      final result = a.lerp(b, 0.5) as EnjoyThemeTokens;

      expect(result.space4, 6);
      expect(result.space8, 12);
      expect(result.space12, 18);
      expect(result.space16, 24);
      expect(result.space20, 30);
      expect(result.space24, 36);
      expect(result.space32, 48);
      expect(result.space40, 60);

      expect(result.radiusSm, 12);
      expect(result.radiusMd, 18);
      expect(result.radiusLg, 24);
      expect(result.radiusXl, 31);
      expect(result.radiusFull, 1498.5);

      expect(result.breakpointCompact, 900);
      expect(result.breakpointRail, 1350);

      expect(result.hubMaxWidth, 1260);
      expect(result.pageGutterCompact, 24);
      expect(result.pageGutter, 44);
      expect(result.sidebarWidth, 370);
      expect(result.bottomNavHeight, 100);
      expect(result.modalMaxWidth, 600);
      expect(result.modalMaxWidthLarge, 840);
      expect(result.focusRingWidth, 3);
    });

    test('t=0.5 produces correct midpoint for durations', () {
      final result = a.lerp(b, 0.5) as EnjoyThemeTokens;

      expect(result.motionFast, const Duration(milliseconds: 260));
      expect(result.motionStandard, const Duration(milliseconds: 400));
      expect(result.motionMedium, const Duration(milliseconds: 330));
    });

    test('t=0.5 lerps colors', () {
      final result = a.lerp(b, 0.5) as EnjoyThemeTokens;

      expect(result.echoActive, Color.lerp(a.echoActive, b.echoActive, 0.5));
      expect(result.scoreGood, Color.lerp(a.scoreGood, b.scoreGood, 0.5));
      expect(result.scoreWarn, Color.lerp(a.scoreWarn, b.scoreWarn, 0.5));
      expect(result.scoreBad, Color.lerp(a.scoreBad, b.scoreBad, 0.5));
      expect(
        result.scoreGoodContainer,
        Color.lerp(a.scoreGoodContainer, b.scoreGoodContainer, 0.5),
      );
      expect(
        result.scoreWarnContainer,
        Color.lerp(a.scoreWarnContainer, b.scoreWarnContainer, 0.5),
      );
      expect(
        result.scoreBadContainer,
        Color.lerp(a.scoreBadContainer, b.scoreBadContainer, 0.5),
      );
      expect(result.ccBadge, Color.lerp(a.ccBadge, b.ccBadge, 0.5));
    });

    test('t=0.25 produces correct quarter-point values', () {
      final result = a.lerp(b, 0.25) as EnjoyThemeTokens;

      expect(result.space4, 5);
      expect(result.space40, 50);
      expect(result.radiusSm, 10);
      expect(result.focusRingWidth, 2.5);
    });
  });

  group('value equality', () {
    test('EnjoyThemeTokens equal builds match and copyWith differs', () {
      final a = EnjoyThemeTokens.build(const ColorScheme.dark());
      final b = EnjoyThemeTokens.build(const ColorScheme.dark());
      final light = EnjoyThemeTokens.build(const ColorScheme.light());

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(light)));

      final shadowChanged = a.copyWith(
        shadowLift: const [BoxShadow(color: Color(0xFF000000), blurRadius: 99)],
      );
      expect(a, isNot(equals(shadowChanged)));

      final opacityChanged = a.copyWith(echoLensOpacity: const [1, 0.5]);
      expect(a, isNot(equals(opacityChanged)));

      final spaceChanged = a.copyWith(space4: 5);
      expect(a, isNot(equals(spaceChanged)));

      final shadowCopy = a.copyWith(
        shadowLift: List<BoxShadow>.from(a.shadowLift),
      );
      expect(a, equals(shadowCopy));
      expect(a.hashCode, equals(shadowCopy.hashCode));
    });

    test(
      'TranscriptTypographyTokens equal builds match and copyWith differs',
      () {
        final base = ThemeData.dark().textTheme;
        const scheme = ColorScheme.dark();
        final a = TranscriptTypographyTokens.build(
          useSerif: true,
          base: base,
          scheme: scheme,
        );
        final b = TranscriptTypographyTokens.build(
          useSerif: true,
          base: base,
          scheme: scheme,
        );

        expect(a, equals(b));
        expect(a.hashCode, equals(b.hashCode));
        expect(a, isNot(equals(a.clean())));
        expect(
          a,
          isNot(
            equals(
              a.copyWith(
                timestampStyle: a.timestampStyle.copyWith(fontSize: 9),
              ),
            ),
          ),
        );
      },
    );
  });
}
