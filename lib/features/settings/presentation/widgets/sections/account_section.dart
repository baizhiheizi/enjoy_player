/// Settings → Account & Security: edit profile, sign out, and delete account.
library;

import 'dart:async';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_avatar.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_icon_tile.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/settings_row.dart';
import 'package:enjoy_player/domain/subscription_tier.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/presentation/subscription_tier_label.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/delete_account_flow.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/profile_identity.dart';
import 'package:enjoy_player/features/subscription/application/current_tier_provider.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/subscription/presentation/delete_account_store_notice.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class AccountSection extends ConsumerStatefulWidget {
  const AccountSection({super.key});

  @override
  ConsumerState<AccountSection> createState() => _AccountSectionState();
}

class _AccountSectionState extends ConsumerState<AccountSection> {
  bool _signingOut = false;
  bool _deletingAccount = false;

  bool get _accountActionBusy => _signingOut || _deletingAccount;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final auth = ref.watch(authCtrlProvider).value;

    if (auth is! AuthSignedIn) {
      return EnjoyCard(
        padding: EdgeInsets.all(t.space20),
        clip: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const EnjoyIconTile(
                  icon: EnjoyIcons.person,
                  tone: EnjoyIconTileTone.brand,
                  size: 40,
                ),
                SizedBox(width: t.space12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.settingsSectionAccountSecurity,
                        style: tt.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: t.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.settingsSectionAccountSecurityHint,
                        style: tt.bodySmall?.copyWith(color: t.ink2),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: t.space16),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: EnjoyButton.primary(
                onPressed: () => context.go(AppRoutes.signIn),
                child: Text(l10n.settingsAccountSignIn),
              ),
            ),
          ],
        ),
      );
    }

    final profile = auth.profile;
    final tier = ref.watch(currentTierProvider);
    final tierLabel = subscriptionTierLabel(l10n, tier);

    return EnjoyCard(
      padding: EdgeInsets.zero,
      clip: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: kSettingsRowHorizontalPadding,
              vertical: 16,
            ),
            child: SettingsProfileIdentityRow(
              name: profile.name,
              avatarUrl: profile.avatarUrl,
              secondaryText: profile.email,
              trailing: EnjoyTierBadge(
                label: tierLabel,
                muted: tier == SubscriptionTier.free,
              ),
            ),
          ),
          const SettingsRowDivider(insetForLeading: false),
          SettingsRow(
            leadingIcon: EnjoyIcons.manageAccount,
            title: l10n.profileEditEntry,
            onTap: () => context.push(AppRoutes.profileEdit),
          ),
          const SettingsRowDivider(),
          SettingsRow(
            leadingIcon: EnjoyIcons.signOut,
            title: l10n.authSignOut,
            enabled: !_accountActionBusy,
            showChevron: false,
            trailing: _signingOut
                ? LoadingIcon(size: 16, strokeWidth: 2, color: t.ink2)
                : null,
            onTap: _accountActionBusy
                ? null
                : () => unawaited(_confirmAndSignOut()),
          ),
          const SettingsRowDivider(),
          _DangerAccountRow(
            icon: EnjoyIcons.delete,
            title: l10n.authDeleteAccount,
            semanticsHint: l10n.authDeleteAccountHint,
            busy: _deletingAccount,
            enabled: !_accountActionBusy,
            onTap: () => unawaited(_confirmAndDeleteAccount()),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmAndSignOut() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showEnjoyConfirmDialog(
      context: context,
      title: l10n.profileSignOutConfirmTitle,
      message: l10n.profileSignOutConfirmMessage,
      confirmLabel: l10n.authSignOut,
      useRootNavigator: true,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _signingOut = true);
    try {
      await ref.read(authCtrlProvider.notifier).signOut();
      if (mounted) context.go(AppRoutes.signIn);
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  Future<void> _confirmAndDeleteAccount() async {
    final storeNotice = resolveDeleteAccountStoreNotice(
      ref.read(subscriptionStatusViewProvider).value,
    );
    await confirmAndDeleteAccount(
      context,
      ref,
      storeNotice: storeNotice,
      onDeletingChanged: (deleting) {
        if (mounted) setState(() => _deletingAccount = deleting);
      },
    );
  }
}

class _DangerAccountRow extends StatelessWidget {
  const _DangerAccountRow({
    required this.icon,
    required this.title,
    required this.semanticsHint,
    required this.busy,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String semanticsHint;
  final bool busy;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final color = enabled ? t.danger : t.danger.withValues(alpha: 0.5);

    return Semantics(
      hint: semanticsHint,
      child: EnjoyPressable(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(t.radiusMd),
        pressedScale: kSettingsRowPressedScale,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: kSettingsRowHorizontalPadding,
              vertical: t.space12 - 1,
            ),
            child: Row(
              children: [
                DecoratedBox(
                  decoration: ShapeDecoration(
                    color: t.danger.withValues(alpha: 0.12),
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(t.radiusSm),
                    ),
                  ),
                  child: SizedBox(
                    width: kSettingsRowLeadingSize,
                    height: kSettingsRowLeadingSize,
                    child: Center(
                      child: busy
                          ? LoadingIcon(
                              size: 16,
                              strokeWidth: 2,
                              color: t.danger,
                            )
                          : Icon(icon, size: 17, color: color),
                    ),
                  ),
                ),
                const SizedBox(width: kSettingsRowLeadingGap),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tt.titleMedium?.copyWith(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w500,
                      letterSpacing: enjoyLetterSpacing(context, -0.15),
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
