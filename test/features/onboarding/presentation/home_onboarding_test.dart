import 'dart:async';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/onboarding/application/onboarding_controller.dart';
import 'package:enjoy_player/features/onboarding/application/onboarding_progress_provider.dart';
import 'package:enjoy_player/features/onboarding/domain/onboarding_tip_id.dart';
import 'package:enjoy_player/features/onboarding/domain/tip_eligibility.dart';
import 'package:enjoy_player/features/onboarding/domain/tip_progress.dart';
import 'package:enjoy_player/features/onboarding/presentation/onboarding_showcase_host.dart';
import 'package:enjoy_player/features/onboarding/presentation/onboarding_target.dart';
import 'package:enjoy_player/features/onboarding/presentation/onboarding_tooltip_theme.dart';
import 'package:enjoy_player/features/onboarding/presentation/showcase_view_onboarding_driver.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:showcaseview/showcaseview.dart';

/// Registers ShowcaseView with animations off so [pumpAndSettle] can finish.
class _TestShowcaseHost extends ConsumerStatefulWidget {
  const _TestShowcaseHost({required this.child});

  final Widget child;

  @override
  ConsumerState<_TestShowcaseHost> createState() => _TestShowcaseHostState();
}

class _TestShowcaseHostState extends ConsumerState<_TestShowcaseHost> {
  static const _driver = ShowcaseViewOnboardingDriver();
  late final OnboardingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = ref.read(onboardingControllerProvider.notifier);
    _controller.attachDriver(_driver);
    ShowcaseView.register(
      enableAutoScroll: false,
      disableMovingAnimation: true,
      disableScaleAnimation: true,
      skipIfTargetNotPresent: false,
      onStart: (_, _) {
        ref.read(onboardingControllerProvider.notifier).onShowcaseStarted();
      },
      onFinish: () {
        ref.read(onboardingControllerProvider.notifier).onShowcaseFinished();
      },
      onDismiss: (key) {
        ref
            .read(onboardingControllerProvider.notifier)
            .onShowcaseDismissed(key);
      },
      globalFloatingActionWidget: (context) {
        final l10n = AppLocalizations.of(context)!;
        return FloatingActionWidget(
          right: 16,
          bottom: 24,
          child: TextButton(
            onPressed: () => ShowcaseView.get().dismiss(),
            child: Text(l10n.onboardingTipSkip),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _controller.detachDriver(_driver);
    try {
      ShowcaseView.get().unregister();
    } on Object catch (_) {
      return;
    } finally {
      super.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _HomeTipSurface extends ConsumerStatefulWidget {
  const _HomeTipSurface();

  @override
  ConsumerState<_HomeTipSurface> createState() => _HomeTipSurfaceState();
}

class _HomeTipSurfaceState extends ConsumerState<_HomeTipSurface> {
  var importTaps = 0;
  var craftTaps = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(
        ref
            .read(onboardingControllerProvider.notifier)
            .tryStartHomeEntries(const TriggerContext(routePath: '/')),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        OnboardingTarget(
          tipId: OnboardingTipId.homeCraft,
          onTargetAction: () => setState(() => craftTaps++),
          child: OutlinedButton(
            onPressed: () {
              unawaited(
                ref
                    .read(onboardingControllerProvider.notifier)
                    .onTargetActed(OnboardingTipId.homeCraft),
              );
              setState(() => craftTaps++);
            },
            child: const Text('Craft action'),
          ),
        ),
        const SizedBox(height: 16),
        OnboardingTarget(
          tipId: OnboardingTipId.homeImport,
          onTargetAction: () => setState(() => importTaps++),
          child: FilledButton(
            onPressed: () {
              unawaited(
                ref
                    .read(onboardingControllerProvider.notifier)
                    .onTargetActed(OnboardingTipId.homeImport),
              );
              setState(() => importTaps++);
            },
            child: const Text('Import action'),
          ),
        ),
      ],
    );
  }
}

Widget _harness({required AppDatabase db}) {
  return ProviderScope(
    overrides: [
      deviceGlobalAppDatabaseProvider.overrideWithValue(db),
      appDatabaseProvider.overrideWithValue(db),
    ],
    child: const MaterialApp(
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: Locale('en'),
      home: _TestShowcaseHost(
        child: Scaffold(body: Center(child: _HomeTipSurface())),
      ),
    ),
  );
}

Future<void> _pumpTips(WidgetTester tester) async {
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets('Home tips start with Import then chain to Craft', (
    tester,
  ) async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await tester.pumpWidget(_harness(db: db));
    await _pumpTips(tester);

    expect(find.text(l10n.onboardingTipHomeImportTitle), findsOneWidget);
    expect(find.text(l10n.onboardingTipHomeCraftTitle), findsNothing);

    await tester.tap(find.text('Import action'));
    await _pumpTips(tester);

    expect(find.text(l10n.onboardingTipHomeCraftTitle), findsOneWidget);
  });

  testWidgets('Skip ends Home sequence and persists so tips do not return', (
    tester,
  ) async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await tester.pumpWidget(_harness(db: db));
    await _pumpTips(tester);

    expect(find.text(l10n.onboardingTipHomeImportTitle), findsOneWidget);

    await tester.tap(find.text(l10n.onboardingTipSkip));
    await _pumpTips(tester);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(_HomeTipSurface)),
    );
    final progress = container.read(onboardingProgressProvider).requireValue;
    expect(
      progress.statusOfGlobal(OnboardingTipId.homeImport),
      TipStatus.skipped,
    );
    expect(
      progress.statusOfGlobal(OnboardingTipId.homeCraft),
      TipStatus.skipped,
    );

    await container
        .read(onboardingControllerProvider.notifier)
        .tryStartHomeEntries(const TriggerContext(routePath: '/'));
    await _pumpTips(tester);

    expect(find.text(l10n.onboardingTipHomeImportTitle), findsNothing);
    expect(find.text(l10n.onboardingTipHomeCraftTitle), findsNothing);
  });

  testWidgets(
    'OnboardingTooltipTheme uses opaque raised surface, ink/ink2, scrim, and radiusControl in light and dark',
    (tester) async {
      for (final brightness in Brightness.values) {
        final scheme = ColorScheme.fromSeed(
          seedColor: const Color(0xFF7B61FF),
          brightness: brightness,
        );
        final tokens = EnjoyThemeTokens.build(scheme);
        late BuildContext captured;
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey<Brightness>(brightness),
            theme: ThemeData(colorScheme: scheme, extensions: [tokens]),
            home: Builder(
              builder: (context) {
                captured = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        expect(
          OnboardingTooltipTheme.tooltipBackground(captured),
          tokens.raised,
        );
        expect(OnboardingTooltipTheme.tooltipBackground(captured).a, 1.0);
        expect(OnboardingTooltipTheme.titleStyle(captured)?.color, tokens.ink);
        expect(
          OnboardingTooltipTheme.descriptionStyle(captured)?.color,
          tokens.ink2,
        );
        expect(OnboardingTooltipTheme.overlayColor(captured), tokens.scrim);
        expect(
          OnboardingTooltipTheme.targetBorderRadius(captured),
          BorderRadius.circular(tokens.radiusControl),
        );
      }
    },
  );

  testWidgets(
    'OnboardingShowcaseHost renders solid EnjoyButton.secondary Skip pill with directional alignment',
    (tester) async {
      final scheme = ColorScheme.fromSeed(
        seedColor: const Color(0xFF7B61FF),
        brightness: Brightness.dark,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            deviceGlobalAppDatabaseProvider.overrideWithValue(db),
            appDatabaseProvider.overrideWithValue(db),
          ],
          child: MaterialApp(
            theme: ThemeData(
              colorScheme: scheme,
              extensions: [EnjoyThemeTokens.build(scheme)],
            ),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('ar'),
            home: const MediaQuery(
              data: MediaQueryData(
                size: Size(400, 800),
                padding: EdgeInsets.only(bottom: 34),
                disableAnimations: true,
              ),
              child: OnboardingShowcaseHost(
                child: Scaffold(body: Center(child: _HomeTipSurface())),
              ),
            ),
          ),
        ),
      );
      await _pumpTips(tester);

      final skipFinder = find.byKey(
        const ValueKey<String>('onboarding-skip-button'),
      );
      expect(skipFinder, findsOneWidget);
      final skipButton = tester.widget<EnjoyButton>(skipFinder);
      expect(skipButton.variant, EnjoyButtonVariant.secondary);
      expect(skipButton.size, EnjoyButtonSize.small);

      final skipRect = tester.getRect(skipFinder);
      expect(skipRect.left, lessThan(100));
      expect(800 - skipRect.bottom, greaterThanOrEqualTo(58));
    },
  );
}
