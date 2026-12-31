/// Shared assessment trigger (toolbar button, hotkey, take menu).
library;

import 'dart:async';

import 'package:azure_speech/azure_speech.dart';
import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/utils/text_normalization.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/shadow_reading/application/recording_assessment_controller.dart';
import 'package:enjoy_player/features/shadow_reading/application/recording_assessment_json.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/assessment_margin.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/assessment_result_dialog.dart';
import 'package:enjoy_player/features/subscription/presentation/credits_failure_actions.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

final _log = logNamed('RecordingAssessment');

String recordingAssessmentFailureMessage(
  AppLocalizations l10n,
  RecordingAssessmentFailureKind kind, {
  String? debugMessage,
  CreditsFailure? creditsFailure,
}) {
  return switch (kind) {
    RecordingAssessmentFailureKind.noRecording => l10n.assessmentNoRecording,
    RecordingAssessmentFailureKind.emptyReference =>
      l10n.assessmentEmptyReference,
    RecordingAssessmentFailureKind.fileTooSmall => l10n.assessmentNoRecording,
    RecordingAssessmentFailureKind.unsupportedLanguage =>
      l10n.assessmentUnavailableLanguage,
    RecordingAssessmentFailureKind.credits =>
      creditsFailure != null
          ? creditsFailureMessage(creditsFailure, l10n)
          : l10n.subscriptionCreditsLimitMessageWithPackages,
    RecordingAssessmentFailureKind.serviceError => l10n.assessmentRunFailed(() {
      final raw = debugMessage == null
          ? null
          : collapseWhitespace(debugMessage);
      if (raw == null || raw.isEmpty) return '—';
      if (raw.length > 120) return '${raw.substring(0, 117)}…';
      return raw;
    }()),
  };
}

/// Locale used for model pronounce on assessment results — same resolution as
/// the Azure assessment run (`und`/empty → learning language fallback).
String? _pronounceLocaleForAssessment(WidgetRef ref, RecordingRow row) {
  final learningLanguage = ref
      .read(appPreferencesCtrlProvider)
      .value
      ?.effectiveLearningLanguage;
  return resolveAzureAssessmentLocaleForPractice(
    row.language,
    learningLanguage: learningLanguage,
  );
}

bool _assessmentUsesMargin(BuildContext context) =>
    MediaQuery.sizeOf(context).width >=
    EnjoyThemeTokens.of(context).breakpointCompact;

/// Shows [assessment] in the wide margin surface, else the centered dialog/sheet.
Future<void> _revealAssessment(
  BuildContext context, {
  required AzurePronunciationAssessmentResult assessment,
  required String? localeTag,
  required String? recordingPath,
  required bool marginWhenWide,
  required int? takeNumber,
  VoidCallback? onReassess,
}) async {
  if (marginWhenWide && _assessmentUsesMargin(context)) {
    await showAssessmentMargin(
      context: context,
      assessment: assessment,
      localeTag: localeTag,
      recordingPath: recordingPath,
      takeNumber: takeNumber,
      onReassess: onReassess,
    );
    return;
  }
  await showAssessmentResultDialog(
    context: context,
    assessment: assessment,
    localeTag: localeTag,
    recordingPath: recordingPath,
    takeNumber: takeNumber,
    onReassess: onReassess,
  );
}

Future<void> triggerRecordingAssessment({
  required BuildContext context,
  required WidgetRef ref,
  required AppLocalizations l10n,
  required RecordingRow row,
  bool forceRun = false,
  bool marginWhenWide = false,
  int? takeNumber,
}) async {
  _log.info(
    'trigger assessment recording=${row.id} forceRun=$forceRun '
    'hasStored=${row.assessmentJson?.trim().isNotEmpty == true} '
    'lang=${row.language} path=${row.localPath}',
  );
  final pronounceLocale = _pronounceLocaleForAssessment(ref, row);

  void reassess() {
    if (!context.mounted) return;
    unawaited(
      triggerRecordingAssessment(
        context: context,
        ref: ref,
        l10n: l10n,
        row: row,
        forceRun: true,
        marginWhenWide: marginWhenWide,
        takeNumber: takeNumber,
      ),
    );
  }

  if (!forceRun) {
    final stored = row.assessmentJson?.trim();
    if (stored != null && stored.isNotEmpty) {
      final parsed = await tryParseStoredAssessmentGated(stored);
      if (!context.mounted) return;
      if (parsed == null) {
        AppNotice.error(context, l10n.assessmentInvalidStored);
        return;
      }
      await _revealAssessment(
        context,
        assessment: parsed,
        localeTag: pronounceLocale,
        recordingPath: row.localPath,
        marginWhenWide: marginWhenWide,
        takeNumber: takeNumber,
        onReassess: reassess,
      );
      return;
    }
  }

  final notifier = ref.read(
    recordingAssessmentControllerProvider(row.id).notifier,
  );
  final outcome = await notifier.run(row);
  if (!context.mounted) return;

  switch (outcome) {
    case RecordingAssessmentSuccess(:final detail):
      await _revealAssessment(
        context,
        assessment: detail,
        localeTag: pronounceLocale,
        recordingPath: row.localPath,
        marginWhenWide: marginWhenWide,
        takeNumber: takeNumber,
        onReassess: reassess,
      );
    case RecordingAssessmentFailure(
      :final kind,
      :final debugMessage,
      :final creditsFailure,
    ):
      final router = GoRouter.of(context);
      final message = recordingAssessmentFailureMessage(
        l10n,
        kind,
        debugMessage: debugMessage,
        creditsFailure: creditsFailure,
      );
      if (kind == RecordingAssessmentFailureKind.credits) {
        AppNotice.info(
          context,
          message,
          action: creditsCtaAction(router, l10n),
        );
      } else {
        AppNotice.error(context, message);
      }
  }
}
