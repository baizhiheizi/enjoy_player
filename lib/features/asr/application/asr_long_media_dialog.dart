/// Pre-flight confirmation dialogs for ASR generation surfacing estimated
/// processing time and credits usage.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/features/asr/domain/asr_estimate.dart';
import 'package:enjoy_player/features/asr/domain/asr_long_form_constants.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

String formatAsrEta(AppLocalizations l10n, int estimatedSeconds) {
  if (estimatedSeconds < 60) {
    final rounded = ((estimatedSeconds + 4) ~/ 5) * 5;
    return l10n.asrEtaSeconds(rounded < 5 ? 5 : rounded);
  }
  final minutes = (estimatedSeconds / 60).round();
  return l10n.asrEtaMinutes(minutes < 1 ? 1 : minutes);
}

/// Shows estimated processing time and credits before launching cloud ASR.
/// Returns `true` when the learner chooses to continue.
Future<bool?> showAsrPreflightDialog(
  BuildContext context, {
  required int mediaDurationSeconds,
}) {
  final estimate = estimateAsrCostAndEta(mediaDurationSeconds);
  final l10n = AppLocalizations.of(context)!;
  final etaLabel = formatAsrEta(l10n, estimate.estimatedSeconds);
  final title = estimate.isLongForm
      ? l10n.asrLongMediaConfirmTitle
      : l10n.asrPreflightTitle;
  final message = estimate.isLongForm
      ? l10n.asrPreflightBodyLong(
          estimate.mediaMinutes,
          etaLabel,
          estimate.estimatedCredits,
        )
      : l10n.asrPreflightBody(etaLabel, estimate.estimatedCredits);
  return showEnjoyConfirmDialog(
    context: context,
    title: title,
    message: message,
    confirmLabel: l10n.asrLongMediaConfirmContinue,
    cancelLabel: l10n.asrLongMediaConfirmCancel,
  );
}

/// Pre-flight confirmation dialog for long media (>= [kLongFormMinDurationSeconds]).
Future<bool?> showAsrLongMediaConfirmDialog(
  BuildContext context, {
  required int mediaDurationSeconds,
}) {
  if (mediaDurationSeconds < kLongFormMinDurationSeconds) {
    return Future.value(true);
  }
  return showAsrPreflightDialog(
    context,
    mediaDurationSeconds: mediaDurationSeconds,
  );
}
