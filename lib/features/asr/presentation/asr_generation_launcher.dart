/// Shared UI entry point for local-file ASR generation.
library;

import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/features/asr/application/asr_failure_messages.dart';
import 'package:enjoy_player/features/asr/application/asr_generation_controller.dart';
import 'package:enjoy_player/features/asr/application/asr_generation_job.dart';
import 'package:enjoy_player/features/asr/application/asr_generation_preflight.dart';
import 'package:enjoy_player/features/asr/presentation/asr_long_media_dialog.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/credits/application/credits_summary_provider.dart';
import 'package:enjoy_player/features/credits/domain/credits_summary.dart';
import 'package:enjoy_player/features/library/presentation/import_failure_dialog.dart';
import 'package:enjoy_player/features/subscription/presentation/credits_failure_actions.dart';
import 'package:enjoy_player/features/transcript/application/transcript_repository_provider.dart';
import 'package:enjoy_player/features/transcript/presentation/import_subtitle_file.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

int _availableCreditsFromSummary(CreditsSummary summary) {
  final daily = summary.dailyLimit > 0
      ? summary.dailyRemaining.clamp(0, summary.dailyLimit)
      : summary.dailyRemaining;
  return daily + summary.permanentAvailable;
}

int? _readLoadedRemainingCredits(WidgetRef ref) {
  if (ref.read(authCtrlProvider).value is! AuthSignedIn) return null;
  final summary = ref.read(creditsSummaryProvider).value;
  if (summary == null) return null;
  return _availableCreditsFromSummary(summary);
}

Future<int?> _loadRemainingCreditsIfSignedIn(WidgetRef ref) async {
  if (ref.read(authCtrlProvider).value is! AuthSignedIn) return null;
  try {
    final summary = await ref.read(creditsSummaryProvider.future);
    return _availableCreditsFromSummary(summary);
  } catch (_) {
    return null;
  }
}

/// Starts ASR only for a local library file and surfaces the terminal outcome.
Future<void> launchAsrGeneration(
  BuildContext context,
  WidgetRef ref, {
  required String mediaId,
  VoidCallback? onTrySample,
}) async {
  final preflight = ref.read(asrGenerationPreflightProvider);
  final source = await preflight.resolveLocalSource(mediaId);
  if (source == null) {
    if (context.mounted) {
      AppNotice.error(
        context,
        asrMessageForKey(
          AppLocalizations.of(context)!,
          'asrErrorUnsupportedSource',
        ),
      );
    }
    return;
  }

  final prefs = ref.read(appPreferencesCtrlProvider).value;
  final autoDetected = await ref
      .read(transcriptRepositoryProvider)
      .autoDetectLocalSubtitlesIfMissing(
        mediaId,
        nativeLanguage: prefs?.effectiveNativeLanguage,
        learningLanguage: prefs?.effectiveLearningLanguage,
      );
  if (autoDetected > 0) {
    if (context.mounted) {
      AppNotice.success(
        context,
        AppLocalizations.of(context)!
            .asrPreflightLocalSubtitlesFound(autoDetected),
      );
    }
    return;
  }

  final initialDurationSeconds = await preflight.lookupDurationSeconds(mediaId);
  if (initialDurationSeconds == null) {
    if (context.mounted) {
      AppNotice.error(
        context,
        asrMessageForKey(
          AppLocalizations.of(context)!,
          'asrErrorUnsupportedSource',
        ),
      );
    }
    return;
  }
  if (!context.mounted) return;
  final cachedCredits = _readLoadedRemainingCredits(ref);
  final selection = await showAsrPreflightDialog(
    context,
    mediaDurationSeconds: initialDurationSeconds,
    initialLanguage: source.language,
    remainingCredits: cachedCredits,
    loadRemainingCredits: cachedCredits == null
        ? () => _loadRemainingCreditsIfSignedIn(ref)
        : null,
  );
  if (selection == null) return;
  if (!context.mounted) return;
  final confirmedDurationSeconds = await preflight.lookupDurationSeconds(
    mediaId,
  );
  if (confirmedDurationSeconds == null) {
    if (context.mounted) {
      AppNotice.error(
        context,
        asrMessageForKey(
          AppLocalizations.of(context)!,
          'asrErrorUnsupportedSource',
        ),
      );
    }
    return;
  }
  if (!context.mounted) return;

  await ref
      .read(asrGenerationControllerProvider(mediaId).notifier)
      .generateTranscript(
        mediaSourceUri: source.uri,
        kind: source.kind,
        language: selection.language,
        autoDetect: selection.autoDetect,
      );
  if (!context.mounted) return;

  final job = ref.read(asrGenerationControllerProvider(mediaId)).value;
  if (job?.phase == AsrGenerationPhase.success) {
    AppNotice.success(
      context,
      asrMessageForKey(AppLocalizations.of(context)!, 'asrStatusSuccess'),
    );
  } else if (job?.phase == AsrGenerationPhase.error) {
    final l10n = AppLocalizations.of(context)!;
    final failure = job!.creditsFailure;
    if (failure != null) {
      final router = GoRouter.of(context);
      AppNotice.error(
        context,
        failure.requiredCredits != null
            ? creditsFailureMessage(failure, l10n)
            : asrMessageForKey(l10n, job.errorMessage),
        action: creditsCtaAction(router, l10n),
      );
      return;
    }

    final action = await showImportFailureDialog(
      context,
      message: asrMessageForKey(l10n, job.errorMessage),
    );
    if (!context.mounted) return;
    switch (action) {
      case ImportFailureAction.retry:
        await launchAsrGeneration(
          context,
          ref,
          mediaId: mediaId,
          onTrySample: onTrySample,
        );
      case ImportFailureAction.chooseSubtitle:
        await pickAndImportSubtitleFile(context, ref, mediaId);
      case ImportFailureAction.trySample:
        if (onTrySample != null) {
          onTrySample();
        } else {
          context.go('/?sample=1');
        }
      case null:
        break;
    }
  }
}
