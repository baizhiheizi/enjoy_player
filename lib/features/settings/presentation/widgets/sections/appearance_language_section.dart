/// Appearance & Language row body — theme and display/learning/native pickers.
library;

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/presentation/language_labels.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_icon_tile.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_segmented_control.dart';
import 'package:enjoy_player/core/theme/widgets/error_state.dart';
import 'package:enjoy_player/core/theme/widgets/language_choice_sheet.dart';
import 'package:enjoy_player/core/theme/widgets/settings_row.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/library/presentation/widgets/content_language_picker.dart';
import 'package:enjoy_player/features/settings/presentation/language_preference_change_flow.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const double _kThemeStackBelowWidth = 460;

class AppearanceLanguageSectionBody extends ConsumerWidget {
  const AppearanceLanguageSectionBody({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final prefs = ref.watch(appPreferencesCtrlProvider);
    final signedIn = ref.watch(authIsSignedInProvider);
    final langSubtitle = signedIn
        ? l10n.settingsLanguageSubtitleSignedIn
        : l10n.settingsLanguageSubtitleDeviceOnly;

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
            _ThemePreferenceRow(
              themeMode: state.themeMode,
              onChanged: (mode) => ref
                  .read(appPreferencesCtrlProvider.notifier)
                  .setThemeMode(mode),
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
                if (picked == null || !context.mounted) {
                  return;
                }
                await applyDisplayLanguageChange(
                  context,
                  ref,
                  current: state,
                  pickedTag: picked,
                );
              },
            ),
            const SettingsRowDivider(),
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
                      if (picked == null || !context.mounted) {
                        return;
                      }
                      await applyNativeLanguageChange(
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
      loading: () => Padding(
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
      error: (e, s) => ErrorState(
        message: l10n.errorGenericLoadFailed,
        onRetry: () => ref.invalidate(appPreferencesCtrlProvider),
      ),
    );
  }
}

class _ThemePreferenceRow extends StatelessWidget {
  const _ThemePreferenceRow({required this.themeMode, required this.onChanged});

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final isSystem = themeMode == ThemeMode.system;
    final icon = switch (themeMode) {
      ThemeMode.light => EnjoyIcons.sun,
      ThemeMode.dark => EnjoyIcons.moon,
      ThemeMode.system => EnjoyIcons.monitor,
    };

    final segments = [
      EnjoySegment(
        value: ThemeMode.system,
        label: l10n.settingsAppearanceThemeSystem,
      ),
      EnjoySegment(
        value: ThemeMode.light,
        label: l10n.settingsAppearanceThemeLight,
      ),
      EnjoySegment(
        value: ThemeMode.dark,
        label: l10n.settingsAppearanceThemeDark,
      ),
    ];

    Widget titleBlock() => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l10n.settingsAppearanceTheme,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: tt.titleMedium?.copyWith(
            fontSize: 14.5,
            fontWeight: FontWeight.w500,
            letterSpacing: enjoyLetterSpacing(context, -0.15),
            color: t.ink,
          ),
        ),
        const SizedBox(height: 2),
        SizedBox(
          height: 18,
          child: isSystem
              ? Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    l10n.settingsThemeDarkLocked,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tt.bodySmall?.copyWith(color: t.ink2, height: 1.3),
                  ),
                )
              : null,
        ),
      ],
    );

    return LayoutBuilder(
      builder: (ctx, constraints) {
        final stackBelow = MediaQuery.textScalerOf(ctx)
            .scale(_kThemeStackBelowWidth);
        final stacked = constraints.maxWidth < stackBelow;
        final control = EnjoySegmentedControl<ThemeMode>(
          compact: true,
          expand: stacked,
          segments: segments,
          value: themeMode,
          onChanged: onChanged,
        );

        return Padding(
          padding: EdgeInsets.symmetric(
            horizontal: kSettingsRowHorizontalPadding,
            vertical: t.space12 - 1,
          ),
          child: stacked
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        EnjoyIconTile(
                          icon: icon,
                          size: kSettingsRowLeadingSize,
                        ),
                        const SizedBox(width: kSettingsRowLeadingGap),
                        Expanded(child: titleBlock()),
                      ],
                    ),
                    SizedBox(height: t.space12),
                    control,
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    EnjoyIconTile(icon: icon, size: kSettingsRowLeadingSize),
                    const SizedBox(width: kSettingsRowLeadingGap),
                    Expanded(child: titleBlock()),
                    SizedBox(width: t.space12),
                    control,
                  ],
                ),
        );
      },
    );
  }
}

String appearanceThemeModeLabel(AppLocalizations l10n, ThemeMode mode) {
  switch (mode) {
    case ThemeMode.light:
      return l10n.settingsAppearanceThemeLight;
    case ThemeMode.dark:
      return l10n.settingsAppearanceThemeDark;
    case ThemeMode.system:
      return l10n.settingsAppearanceThemeSystem;
  }
}
