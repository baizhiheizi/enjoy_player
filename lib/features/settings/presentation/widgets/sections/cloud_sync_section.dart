/// Cloud sync row body — status pill, sign-in prompt, loading/error states.
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/settings_row.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class CloudSyncSectionBody extends ConsumerWidget {
  const CloudSyncSectionBody({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final auth = ref.watch(authCtrlProvider);
    final queueCounts = ref.watch(
      syncQueueSnapshotProvider.select(
        (async) => (
          isLoading: async.isLoading,
          hasError: async.hasError,
          retryablePending: async.value?.retryablePending ?? 0,
          permanentlyFailed: async.value?.permanentlyFailed ?? 0,
        ),
      ),
    );

    return auth.when(
      data: (state) {
        if (state is AuthSignedIn) {
          if (queueCounts.hasError) {
            return SettingsRow(
              leadingIcon: EnjoyIcons.cloudSync,
              title: l10n.syncSettingsTileTitle,
              subtitle: l10n.error,
              valueBadge: SettingsValuePill(
                icon: EnjoyIcons.error,
                label: l10n.error,
                foregroundColor: t.danger,
              ),
              onTap: () => context.push('/settings/sync'),
            );
          }
          if (queueCounts.isLoading) {
            return SettingsRow(
              leadingIcon: EnjoyIcons.cloudSync,
              title: l10n.syncSettingsTileTitle,
              subtitle: l10n.loading,
              valueBadge: Skeleton.line(
                width: 100,
                height: 26,
                borderRadius: BorderRadius.circular(t.radiusFull),
              ),
              onTap: () => context.push('/settings/sync'),
            );
          }
          return SettingsRow(
            leadingIcon: EnjoyIcons.cloudSync,
            title: l10n.syncSettingsTileTitle,
            subtitle: l10n.settingsSectionSyncHint,
            valueBadge: SyncQueueStatusPill(
              retryablePending: queueCounts.retryablePending,
              permanentlyFailed: queueCounts.permanentlyFailed,
              l10n: l10n,
            ),
            onTap: () => context.push('/settings/sync'),
          );
        }
        return SettingsRow(
          leadingIcon: EnjoyIcons.cloudOff,
          title: l10n.syncSettingsTileTitle,
          subtitle: l10n.syncSettingsTileSubtitleSignedOut,
          onTap: () => context.push('/settings/sync'),
        );
      },
      loading: () => SettingsRow(
        leading: Skeleton.circle(diameter: kSettingsRowLeadingSize),
        title: l10n.syncSettingsTileTitle,
        enabled: true,
        showChevron: false,
      ),
      error: (Object e, StackTrace s) => Padding(
        padding: EdgeInsets.all(t.space16),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: t.ground,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(t.radiusLg),
              side: BorderSide(color: t.danger.withValues(alpha: 0.35)),
            ),
          ),
          child: Padding(
            padding: EdgeInsets.all(t.space16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.settingsAuthLoadFailed,
                  style: tt.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: t.ink,
                  ),
                ),
                SizedBox(height: t.space12),
                EnjoyButton.secondary(
                  size: EnjoyButtonSize.small,
                  onPressed: () => ref.invalidate(authCtrlProvider),
                  child: Text(l10n.retry),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Sync queue status pill — up-to-date check, waiting/failed counts.
class SyncQueueStatusPill extends StatelessWidget {
  const SyncQueueStatusPill({
    super.key,
    required this.retryablePending,
    required this.permanentlyFailed,
    required this.l10n,
  });

  final int retryablePending;
  final int permanentlyFailed;
  final AppLocalizations l10n;

  String get label {
    if (retryablePending == 0 && permanentlyFailed == 0) {
      return l10n.syncSettingsTileSubtitleUpToDate;
    }
    return l10n.syncSettingsTileSubtitleCounts(
      retryablePending,
      permanentlyFailed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    if (retryablePending == 0 && permanentlyFailed == 0) {
      return SettingsValuePill(
        icon: EnjoyIcons.checkCircle,
        label: label,
        foregroundColor: t.brandInk,
      );
    }
    final hasFailed = permanentlyFailed > 0;
    return SettingsValuePill(
      icon: hasFailed ? EnjoyIcons.warning : EnjoyIcons.hourglass,
      label: label,
      foregroundColor: hasFailed ? t.danger : t.ink,
    );
  }
}
