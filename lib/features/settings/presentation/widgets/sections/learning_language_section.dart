/// Learning & Language settings body — daily goal plus instant-apply languages.
library;

import 'dart:async';

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/presentation/language_labels.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/error_state.dart';
import 'package:enjoy_player/core/theme/widgets/language_choice_sheet.dart';
import 'package:enjoy_player/core/theme/widgets/settings_row.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/library/presentation/widgets/content_language_picker.dart';
import 'package:enjoy_player/features/settings/presentation/language_preference_change_flow.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/daily_goal_sheet.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class LearningLanguageSectionBody extends ConsumerWidget {
  const LearningLanguageSectionBody({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final prefs = ref.watch(appPreferencesCtrlProvider);
    final signedIn = ref.watch(authIsSignedInProvider);
    final goalMinutes = ref.watch(
      authCtrlProvider.select((auth) {
        final state = auth.value;
        return state is AuthSignedIn ? state.profile.goal : null;
      }),
    );
    final langSubtitle = signedIn
        ? l10n.settingsLanguageSubtitleSignedIn
        : l10n.settingsLanguageSubtitleDeviceOnly;

    final goalRow = signedIn
        ? SettingsRow(
            leadingIcon: EnjoyIcons.target,
            title: l10n.profileSectionGoal,
            subtitle: l10n.settingsDailyGoalSubtitle,
            valueBadge: SettingsValuePill(
              label: goalMinutes != null
                  ? l10n.profileGoalPresetMinutes(goalMinutes)
                  : l10n.profileSetDailyGoal,
              foregroundColor: goalMinutes != null ? t.ink2 : t.brandInk,
              mono: goalMinutes != null,
            ),
            onTap: () => unawaited(
              showDailyGoalSheet(context, ref, currentGoal: goalMinutes),
            ),
          )
        : null;

    return prefs.when(
      data: (state) {
        final displayLang = localeToBcp47(state.effectiveDisplayLocale);
        final learn = state.effectiveLearningLanguage;
        final native = state.effectiveNativeLanguage;
        final nativeChoices = allowedNativeTags(learn);
        String labelForTag(String tag) => focusLanguageLabel(l10n, tag);
        final nativeLocked = nativeChoices.length <= 1;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (goalRow != null) ...[goalRow, const SettingsRowDivider()],
            SettingsRow(
              leadingIcon: EnjoyIcons.translate,
              title: l10n.settingsAppearanceLearningLanguage,
              subtitle: l10n.settingsLearningLanguageSubtitle,
              valueBadge: SettingsValuePill(label: labelForTag(learn)),
              showChevron: true,
              onTap: () async {
                final picked = await showFocusLanguagePicker(
                  context: context,
                  selectedValue: learn,
                );
                if (picked == null || !context.mounted) return;
                await applyLearningLanguageChange(
                  context,
                  ref,
                  current: state,
                  pickedTag: picked,
                );
              },
            ),
            const SettingsRowDivider(),
            SettingsRow(
              leadingIcon: EnjoyIcons.speak,
              title: l10n.settingsAppearanceNativeLanguage,
              subtitle: nativeLocked
                  ? l10n.settingsNativeLanguageGateSubtitle
                  : null,
              enabled: !nativeLocked,
              valueBadge: SettingsValuePill(label: labelForTag(native)),
              showChevron: !nativeLocked,
              onTap: nativeLocked
                  ? null
                  : () async {
                      final opts = <LanguageChoiceOption>[
                        for (final tag in nativeChoices)
                          LanguageChoiceOption(
                            value: tag,
                            label: labelForTag(tag),
                          ),
                      ];
                      final picked = await showLanguageChoiceSheet(
                        context: context,
                        title: l10n.settingsLanguagePickerTitleNative,
                        options: opts,
                        selectedValue: native,
                      );
                      if (picked == null || !context.mounted) return;
                      await applyNativeLanguageChange(
                        context,
                        ref,
                        current: state,
                        pickedTag: picked,
                      );
                    },
            ),
            const SettingsRowDivider(),
            SettingsRow(
              leadingIcon: EnjoyIcons.language,
              title: l10n.settingsAppearanceDisplayLanguage,
              subtitle: langSubtitle,
              valueBadge: SettingsValuePill(label: labelForTag(displayLang)),
              showChevron: true,
              onTap: () async {
                final opts = <LanguageChoiceOption>[
                  for (final loc in kAppDisplayLocales)
                    LanguageChoiceOption(
                      value: localeToBcp47(loc),
                      label: labelForTag(localeToBcp47(loc)),
                    ),
                ];
                final picked = await showLanguageChoiceSheet(
                  context: context,
                  title: l10n.settingsLanguagePickerTitleDisplay,
                  options: opts,
                  selectedValue: displayLang,
                );
                if (picked == null || !context.mounted) return;
                await applyDisplayLanguageChange(
                  context,
                  ref,
                  current: state,
                  pickedTag: picked,
                );
              },
            ),
          ],
        );
      },
      loading: () => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (goalRow != null) ...[goalRow, const SettingsRowDivider()],
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Skeleton.line(width: double.infinity, height: 18),
                const SizedBox(height: 16),
                Skeleton.line(width: 220, height: 14),
                const SizedBox(height: 12),
                Skeleton.line(width: 180, height: 14),
              ],
            ),
          ),
        ],
      ),
      error: (_, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (goalRow != null) ...[goalRow, const SettingsRowDivider()],
          ErrorState(
            message: l10n.errorGenericLoadFailed,
            onRetry: () => ref.invalidate(appPreferencesCtrlProvider),
          ),
        ],
      ),
    );
  }
}
