/// Phone Settings hub (below [kSettingsTwoPaneMinWidth]).
library;

import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/platform/package_info_provider.dart';
import 'package:enjoy_player/core/release/distribution_channel.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_icon_tile.dart';
import 'package:enjoy_player/core/theme/widgets/settings_row.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/presentation/subscription_tier_label.dart';
import 'package:enjoy_player/features/settings/application/settings_search_query_provider.dart';
import 'package:enjoy_player/features/settings/domain/settings_search_entry.dart';
import 'package:enjoy_player/features/settings/presentation/settings_section_spec.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/appearance_device_section.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/cloud_sync_section.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/settings_layout_single_column.dart';
import 'package:enjoy_player/features/subscription/application/current_tier_provider.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/update/application/update_controller.dart';
import 'package:enjoy_player/features/update/presentation/update_notification_dot.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class SettingsLayoutHub extends ConsumerWidget {
  const SettingsLayoutHub({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = ref.watch(settingsSearchQueryProvider);
    if (query.trim().isNotEmpty) {
      return const SettingsLayoutSingleColumn();
    }

    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final sections = visibleSettingsSections(l10n, '');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (sections.isNotEmpty)
          EnjoyCard(
            padding: EdgeInsets.zero,
            clip: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < sections.length; i++) ...[
                  _HubSectionRow(spec: sections[i]),
                  if (i < sections.length - 1) const SettingsRowDivider(),
                ],
              ],
            ),
          ),
        SizedBox(height: t.space20),
        const _VersionFooter(),
        SizedBox(height: t.space32),
      ],
    );
  }
}

class _HubSectionRow extends ConsumerWidget {
  const _HubSectionRow({required this.spec});

  final SettingsSectionSpec spec;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final value = _value(ref, l10n);
    final showUpdateDot =
        spec.sectionId == SettingsSectionIds.privacyAbout &&
        isDirectDistributionChannel &&
        ref.watch(updateAvailableBadgeProvider);

    Widget? trailing;
    if (value != null || showUpdateDot) {
      trailing = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showUpdateDot) ...[
            UpdateNotificationDot(
              ringColor: t.paper,
              semanticsLabel: l10n.updateAvailableBadgeSemantics,
            ),
            if (value != null) SizedBox(width: t.space8),
          ],
          if (value != null)
            ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: kSettingsRowValueTextMaxWidth,
              ),
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tt.bodySmall?.copyWith(fontSize: 13, color: t.ink3),
              ),
            ),
        ],
      );
    }

    return SettingsRow(
      leadingIcon: spec.icon,
      leadingIconTone: switch (spec.sectionId) {
        SettingsSectionIds.syncServices => EnjoyIconTileTone.original,
        SettingsSectionIds.learningLanguage => EnjoyIconTileTone.brand,
        _ => EnjoyIconTileTone.neutral,
      },
      title: spec.title(l10n),
      trailing: trailing,
      onTap: () => context.push(_routeFor(spec.sectionId)),
    );
  }

  String? _value(WidgetRef ref, AppLocalizations l10n) {
    switch (spec.sectionId) {
      case SettingsSectionIds.learningLanguage:
        final goal = ref.watch(
          authCtrlProvider.select((a) {
            final v = a.value;
            return v is AuthSignedIn ? v.profile.goal : null;
          }),
        );
        return goal != null ? l10n.profileGoalPresetMinutes(goal) : null;
      case SettingsSectionIds.appearanceDevice:
        final themeMode = ref.watch(
          appPreferencesCtrlProvider.select((p) => p.value?.themeMode),
        );
        if (themeMode == null) return null;
        return appearanceThemeModeLabel(l10n, themeMode);
      case SettingsSectionIds.syncServices:
        final signedIn = ref.watch(
          authCtrlProvider.select((a) => a.value is AuthSignedIn),
        );
        if (!signedIn) return null;
        final counts = ref.watch(
          syncQueueSnapshotProvider.select((s) {
            final v = s.value;
            return v == null
                ? null
                : (retryable: v.retryablePending, failed: v.permanentlyFailed);
          }),
        );
        if (counts == null) return null;
        return SyncQueueStatusPill(
          retryablePending: counts.retryable,
          permanentlyFailed: counts.failed,
          l10n: l10n,
        ).label;
      case SettingsSectionIds.accountSecurity:
        final signedIn = ref.watch(
          authCtrlProvider.select((a) => a.value is AuthSignedIn),
        );
        if (!signedIn) return null;
        return subscriptionTierLabel(l10n, ref.watch(currentTierProvider));
      case SettingsSectionIds.privacyAbout:
        return ref.watch(packageInfoProvider.select((p) => p.value?.version));
      case _:
        return null;
    }
  }

  String _routeFor(String sectionId) {
    return switch (sectionId) {
      SettingsSectionIds.learningLanguage => AppRoutes.settingsLearningLanguage,
      SettingsSectionIds.appearanceDevice => AppRoutes.settingsAppearanceDevice,
      SettingsSectionIds.syncServices => AppRoutes.settingsSyncServices,
      SettingsSectionIds.accountSecurity => AppRoutes.settingsAccountSecurity,
      SettingsSectionIds.privacyAbout => AppRoutes.settingsPrivacyAbout,
      SettingsSectionIds.developer => AppRoutes.settingsDeveloper,
      _ => AppRoutes.settings,
    };
  }
}

class _VersionFooter extends ConsumerWidget {
  const _VersionFooter();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final info = ref.watch(packageInfoProvider).value;

    return Text.rich(
      TextSpan(
        text: l10n.appTitle,
        children: [
          if (info != null)
            TextSpan(
              text: ' ${info.version} (${info.buildNumber})',
              style: enjoyMonoStyle(context, size: 12.5, color: t.ink3),
            ),
        ],
      ),
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(fontSize: 12.5, color: t.ink3),
    );
  }
}
