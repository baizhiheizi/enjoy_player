/// Appearance & Device body — theme, microphone picker, and desktop shortcuts.
library;

import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_icon_tile.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_segmented_control.dart';
import 'package:enjoy_player/core/theme/widgets/settings_row.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/core/window/desktop_window.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/keyboard_shortcuts_section.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/recording_section.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const double _kThemeStackBelowWidth = 460;

class AppearanceDeviceSectionBody extends ConsumerWidget {
  const AppearanceDeviceSectionBody({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesCtrlProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        prefs.when(
          data: (state) => _ThemePreferenceRow(
            themeMode: state.themeMode,
            onChanged: (mode) => ref
                .read(appPreferencesCtrlProvider.notifier)
                .setThemeMode(mode),
          ),
          loading: () => Padding(
            padding: const EdgeInsets.all(24),
            child: Skeleton.line(width: double.infinity, height: 18),
          ),
          error: (_, _) => const SizedBox.shrink(),
        ),
        const SettingsRowDivider(),
        const RecordingSectionBody(),
        if (isDesktop) ...[
          const SettingsRowDivider(),
          const KeyboardShortcutsSectionBody(),
        ],
      ],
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
