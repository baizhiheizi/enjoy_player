/// [OnboardingShowcaseDriver] backed by `ShowcaseView`.
library;

import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:showcaseview/showcaseview.dart';

import 'package:enjoy_player/features/onboarding/application/onboarding_controller.dart';
import 'package:enjoy_player/features/onboarding/domain/onboarding_tip_id.dart';
import 'package:enjoy_player/features/onboarding/presentation/onboarding_keys.dart';

final class ShowcaseViewOnboardingDriver implements OnboardingShowcaseDriver {
  const ShowcaseViewOnboardingDriver();

  @override
  bool isTargetRendered(OnboardingTipId tip) {
    try {
      return ShowcaseView.get().isTargetRendered(OnboardingKeys.keyFor(tip));
    } on Object {
      return false;
    }
  }

  @override
  void startShowCase(OnboardingTipId tip) {
    ShowcaseView.get().startShowCase([OnboardingKeys.keyFor(tip)]);
  }

  @override
  void dismiss() {
    ShowcaseView.get().dismiss();
  }

  @override
  Future<void> waitForNextFrame() {
    final binding = SchedulerBinding.instance;
    final completer = Completer<void>();
    binding.addPostFrameCallback((_) {
      if (!completer.isCompleted) completer.complete();
    });
    binding.scheduleFrame();
    return completer.future;
  }
}
