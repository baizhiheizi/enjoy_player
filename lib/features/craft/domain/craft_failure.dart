/// Typed failures for the Craft flow.
library;

import 'package:enjoy_player/core/errors/app_failure.dart';

/// What the learner can do next when a Craft failure occurs.
enum CraftFailureAction { retry, signIn }

/// Sealed hierarchy of Craft pipeline failures.
///
/// Each kind maps to a calm, localized message and an actionable next step.
/// Raw exception text MUST NOT reach the user (spec FR-022).
sealed class CraftFailure {
  const CraftFailure(this.action);

  final CraftFailureAction action;
}

final class CraftTranslateFailure extends CraftFailure {
  const CraftTranslateFailure({this.detail}) : super(CraftFailureAction.retry);
  final String? detail;
}

final class CraftTtsFailure extends CraftFailure {
  const CraftTtsFailure({
    this.detail,
    CraftFailureAction action = CraftFailureAction.retry,
  }) : super(action);

  final String? detail;
}

final class CraftSignInRequiredFailure extends CraftFailure {
  const CraftSignInRequiredFailure() : super(CraftFailureAction.signIn);
}

final class CraftOfflineFailure extends CraftFailure {
  const CraftOfflineFailure() : super(CraftFailureAction.retry);
}

final class CraftAsrFailure extends CraftFailure {
  const CraftAsrFailure() : super(CraftFailureAction.retry);
}

/// Credits-exhausted rejection from any Craft pipeline stage (translate,
/// rewrite, ASR capture, TTS synthesize). Carries the worker envelope so the
/// message spells out the numbers (spec 045) instead of the stage-generic
/// copy; the raw exception text still never reaches the user (FR-022).
final class CraftCreditsFailure extends CraftFailure {
  const CraftCreditsFailure(this.creditsFailure)
    : super(CraftFailureAction.retry);

  final CreditsFailure creditsFailure;
}

final class CraftEmptyTranscriptFailure extends CraftFailure {
  const CraftEmptyTranscriptFailure() : super(CraftFailureAction.retry);
}

final class CraftProRequiredFailure extends CraftFailure {
  const CraftProRequiredFailure() : super(CraftFailureAction.retry);
}

final class CraftLongAudioUploadFailure extends CraftFailure {
  const CraftLongAudioUploadFailure() : super(CraftFailureAction.retry);
}
