/// Localized user-facing messages for [CraftFailure] values.
library;

import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/subscription/presentation/credits_failure_actions.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

extension CraftFailureL10n on CraftFailure {
  String message(AppLocalizations l10n) => switch (this) {
    CraftTranslateFailure() => l10n.craftFailureTranslate,
    CraftTtsFailure() => l10n.craftFailureTts,
    CraftSignInRequiredFailure() => l10n.craftSignInRequired,
    CraftOfflineFailure() => l10n.craftOfflineBanner,
    CraftAsrFailure() => l10n.craftFailureAsr,
    CraftCreditsFailure(:final creditsFailure) => creditsFailureMessage(
      creditsFailure,
      l10n,
    ),
    CraftEmptyTranscriptFailure() => l10n.craftFailureEmptyTranscript,
    CraftProRequiredFailure() => l10n.craftVoiceProLocked,
    CraftLongAudioUploadFailure() => l10n.craftLongAudioUploadFailed,
  };
}
