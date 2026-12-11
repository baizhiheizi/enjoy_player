/// Confirmation flow for keeping display, learning, and native languages aligned.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/application/language_preference_rules.dart';
import 'package:enjoy_player/core/presentation/language_labels.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

/// Applies a display-language pick, confirming first if it also updates native.
Future<void> applyDisplayLanguageChange(
  BuildContext context,
  WidgetRef ref, {
  required AppPreferencesState current,
  required String pickedTag,
}) async {
  final currentDisplay = localeToBcp47(current.effectiveDisplayLocale);
  if (tagsEqual(pickedTag, currentDisplay)) return;
  final plan = planDisplayLanguageChange(
    currentLocale: current.effectiveDisplayLocale,
    currentLearning: current.effectiveLearningLanguage,
    currentNative: current.effectiveNativeLanguage,
    pickedDisplayTag: pickedTag,
  );
  await _confirmAndApplyPlan(context, ref, plan);
}

/// Applies a native-language pick, confirming first if it also updates display.
Future<void> applyNativeLanguageChange(
  BuildContext context,
  WidgetRef ref, {
  required AppPreferencesState current,
  required String pickedTag,
}) async {
  if (tagsEqual(pickedTag, current.effectiveNativeLanguage)) return;
  final plan = planNativeLanguageChange(
    currentLocale: current.effectiveDisplayLocale,
    currentLearning: current.effectiveLearningLanguage,
    currentNative: current.effectiveNativeLanguage,
    pickedNativeTag: pickedTag,
  );
  await _confirmAndApplyPlan(context, ref, plan);
}

/// Applies a learning-language pick, confirming first if it also updates display.
Future<void> applyLearningLanguageChange(
  BuildContext context,
  WidgetRef ref, {
  required AppPreferencesState current,
  required String pickedTag,
}) async {
  if (tagsEqual(pickedTag, current.effectiveLearningLanguage)) return;
  final plan = planLearningLanguageChange(
    currentLocale: current.effectiveDisplayLocale,
    currentLearning: current.effectiveLearningLanguage,
    currentNative: current.effectiveNativeLanguage,
    pickedLearningTag: pickedTag,
  );
  await _confirmAndApplyPlan(context, ref, plan);
}

Future<void> _confirmAndApplyPlan(
  BuildContext context,
  WidgetRef ref,
  LanguagePreferenceChangePlan plan,
) async {
  if (plan.needsConfirmation) {
    final l10n = AppLocalizations.of(context)!;
    final displayLabel = focusLanguageLabel(
      l10n,
      localeToBcp47(plan.nextLocale),
    );
    final nativeLabel = focusLanguageLabel(l10n, plan.nextNativeLanguage);
    final learningLabel = focusLanguageLabel(l10n, plan.nextLearningLanguage);
    final message = switch (plan.syncKind!) {
      LanguageChangeSyncKind.displaySyncsNative =>
        l10n.settingsLanguageSyncDisplayToNativeMessage(
          displayLabel,
          nativeLabel,
        ),
      LanguageChangeSyncKind.nativeSyncsDisplay =>
        l10n.settingsLanguageSyncNativeToDisplayMessage(
          nativeLabel,
          displayLabel,
        ),
      LanguageChangeSyncKind.learningSyncsDisplayToNative =>
        l10n.settingsLanguageSyncLearningToDisplayMessage(
          learningLabel,
          displayLabel,
        ),
    };
    final confirmed = await showEnjoyConfirmDialog(
      context: context,
      title: l10n.settingsLanguageSyncDialogTitle,
      message: message,
      confirmLabel: l10n.settingsLanguageSyncConfirmAction,
    );
    if (!confirmed || !context.mounted) return;
  }

  await ref
      .read(appPreferencesCtrlProvider.notifier)
      .applyLanguagePreferenceChangePlan(plan);
}
