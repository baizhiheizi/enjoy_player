/// Settings → Account: signed-in identity card, billing rows, and actions.
library;

import 'package:enjoy_player/core/format/cached_number_format.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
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
import 'package:enjoy_player/features/credits/application/todays_credits_provider.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/profile_identity.dart';
import 'package:enjoy_player/features/subscription/application/current_tier_provider.dart';
import 'package:enjoy_player/features/subscription/application/daily_credits_limit_provider.dart';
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
                        l10n.settingsSectionAccount,
                        style: tt.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: t.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.settingsSectionAccountHint,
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
                onPressed: () => context.go('/sign-in'),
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
    final creditsUsed = ref.watch(todaysCreditsUsedProvider).value;
    final dailyLimit = ref.watch(dailyCreditsLimitProvider);
    final number = cachedDecimalPattern(
      Localizations.localeOf(context).toString(),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        EnjoyCard(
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
                onTap: () => context.push('/profile/edit'),
              ),
              const SettingsRowDivider(),
              SettingsRow(
                leadingIcon: EnjoyIcons.crown,
                title: l10n.profileSubscriptionTile,
                valueBadge: SettingsValuePill(label: tierLabel),
                onTap: () => context.push(kSubscriptionRoutePath),
              ),
              const SettingsRowDivider(),
              SettingsRow(
                leadingIcon: EnjoyIcons.receipt,
                title: l10n.profileCreditsUsageTile,
                valueBadge: creditsUsed == null
                    ? null
                    : SettingsValuePill(
                        label: l10n.settingsAccountCreditsTodayValue(
                          number.format(creditsUsed),
                          number.format(dailyLimit),
                        ),
                      ),
                onTap: () => context.push(kCreditsRoutePath),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            EnjoyButton.secondary(
              icon: _signingOut ? null : EnjoyIcons.signOut,
              onPressed: _accountActionBusy ? null : _confirmAndSignOut,
              child: _signingOut
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Builder(
                          builder: (ctx) => LoadingIcon(
                            size: 15,
                            strokeWidth: 2,
                            color: IconTheme.of(ctx).color ?? t.ink2,
                          ),
                        ),
                        SizedBox(width: t.space8),
                        Text(l10n.authSignOut),
                      ],
                    )
                  : Text(l10n.authSignOut),
            ),
            DeleteAccountButton(
              busy: _deletingAccount,
              onPressed: _accountActionBusy ? null : _confirmAndDeleteAccount,
            ),
          ],
        ),
      ],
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
      if (mounted) context.go('/sign-in');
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
