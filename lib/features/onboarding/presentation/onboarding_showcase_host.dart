/// Registers ShowcaseView once for the app shell.
library;

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/features/onboarding/application/onboarding_controller.dart';
import 'package:enjoy_player/features/onboarding/presentation/showcase_view_onboarding_driver.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:showcaseview/showcaseview.dart';

final _log = logNamed('OnboardingShowcaseHost');

/// Wraps shell content and owns ShowcaseView registration lifecycle.
class OnboardingShowcaseHost extends ConsumerStatefulWidget {
  const OnboardingShowcaseHost({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<OnboardingShowcaseHost> createState() =>
      _OnboardingShowcaseHostState();
}

class _OnboardingShowcaseHostState
    extends ConsumerState<OnboardingShowcaseHost> {
  static const _driver = ShowcaseViewOnboardingDriver();
  late final OnboardingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = ref.read(onboardingControllerProvider.notifier);
    _controller.attachDriver(_driver);
    ShowcaseView.register(
      enableAutoScroll: true,
      skipIfTargetNotPresent: false,
      disableBarrierInteraction: false,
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
        final l10n = AppLocalizations.of(context);
        final bottomInset = MediaQuery.paddingOf(context).bottom;
        return FloatingActionWidget.directional(
          textDirection: Directionality.of(context),
          end: 16,
          bottom: bottomInset + 24,
          child: EnjoyButton.secondary(
            key: const ValueKey<String>('onboarding-skip-button'),
            size: EnjoyButtonSize.small,
            onPressed: () {
              try {
                ShowcaseView.get().dismiss();
              } on Object catch (e, st) {
                _log.warning('dismiss failed', e, st);
              }
            },
            child: Text(l10n?.onboardingTipSkip ?? 'Skip'),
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
    } on Object catch (e, st) {
      _log.fine('unregister: $e', e, st);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
