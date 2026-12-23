/// Confirmation dialog, backend deletion call, and shared button for permanent
/// Enjoy account deletion.
library;

import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/application/app_links.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/release/distribution_channel.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/utils/launch_pay_url.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/subscription/application/membership_actions.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

final _log = logNamed('auth');

/// Prompts for confirmation and permanently deletes the signed-in account.
///
/// Clears local session/database state and navigates to `/sign-in` only after
/// backend deletion succeeds. Returns `true` when deletion completed.
Future<bool> confirmAndDeleteAccount(
  BuildContext context,
  WidgetRef ref, {
  ValueChanged<bool>? onDeletingChanged,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final status = ref.read(subscriptionStatusProvider).valueOrNull;
  final storeNotice = _resolveStoreNotice(status);

  final confirmed = await showEnjoyConfirmDialog(
    context: context,
    title: l10n.authDeleteAccountConfirmTitle,
    content: _DeleteAccountConfirmContent(l10n: l10n, storeNotice: storeNotice),
    confirmLabel: l10n.authDeleteAccountConfirmAction,
    cancelLabel: l10n.authCancel,
    useRootNavigator: true,
    deemphasizeConfirm: true,
  );
  if (!confirmed || !context.mounted) return false;

  onDeletingChanged?.call(true);
  try {
    await ref.read(authCtrlProvider.notifier).deleteAccount();
    final noticeContext = appScaffoldMessengerKey.currentContext ?? context;
    if (noticeContext.mounted) {
      AppNotice.success(noticeContext, l10n.authDeleteAccountSuccess);
    }
    if (context.mounted &&
        ref.read(authCtrlProvider).valueOrNull is! AuthSignedIn) {
      GoRouter.maybeOf(context)?.go('/sign-in');
    }
    return true;
  } on AuthFailure catch (e) {
    final noticeContext = appScaffoldMessengerKey.currentContext ?? context;
    if (noticeContext.mounted) {
      AppNotice.error(noticeContext, _deleteAccountErrorMessage(l10n, e));
    }
    if (e.code == AuthFailureCode.sessionRevoked &&
        context.mounted &&
        ref.read(authCtrlProvider).valueOrNull is! AuthSignedIn) {
      GoRouter.maybeOf(context)?.go('/sign-in');
    }
    return false;
  } on Object catch (e, st) {
    _log.warning('account deletion failed', e, st);
    final noticeContext = appScaffoldMessengerKey.currentContext ?? context;
    if (noticeContext.mounted) {
      AppNotice.error(noticeContext, l10n.authDeleteAccountFailed);
    }
    return false;
  } finally {
    onDeletingChanged?.call(false);
  }
}

/// Destructive ghost button shared by Profile and Settings → Account.
class DeleteAccountButton extends StatelessWidget {
  const DeleteAccountButton({
    super.key,
    required this.onPressed,
    this.busy = false,
  });

  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final enabled = onPressed != null && !busy;
    final color = enabled ? t.danger : null;

    return Semantics(
      hint: l10n.authDeleteAccountHint,
      child: EnjoyButton.ghost(
        onPressed: enabled ? onPressed : null,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (busy)
              LoadingIcon(size: 16, strokeWidth: 2, color: t.danger)
            else
              Icon(EnjoyIcons.delete, size: 17, color: color),
            SizedBox(width: t.space8 - 1),
            Flexible(
              child: Text(
                l10n.authDeleteAccount,
                style: TextStyle(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _StoreNoticeKind { apple, googlePlay }

final class _StoreNotice {
  const _StoreNotice({required this.kind, required this.manageUrl});

  final _StoreNoticeKind kind;
  final String manageUrl;
}

_StoreNotice? _resolveStoreNotice(SubscriptionStatus? status) {
  final autoRenew = status?.autoRenew;
  final hasActiveAppleSub = autoRenew?.provider == 'apple' && autoRenew!.active;
  final hasActiveGooglePlaySub =
      autoRenew?.provider == 'google_play' && autoRenew!.active;
  final isApplePlatform =
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;

  if (hasActiveAppleSub ||
      (!isDirectDistributionChannel &&
          !hasActiveGooglePlaySub &&
          isApplePlatform)) {
    final url =
        (status == null
            ? null
            : MembershipActions.current().forStatus(
                status,
              )[MembershipAction.manageStore]) ??
        kAppleManageSubscriptionsUrl;
    return _StoreNotice(kind: _StoreNoticeKind.apple, manageUrl: url);
  }

  if (hasActiveGooglePlaySub ||
      (!isDirectDistributionChannel &&
          defaultTargetPlatform == TargetPlatform.android)) {
    final url =
        (status == null
            ? null
            : MembershipActions.current().forStatus(
                status,
              )[MembershipAction.manageStore]) ??
        kGooglePlayManageSubscriptionsUrl;
    return _StoreNotice(kind: _StoreNoticeKind.googlePlay, manageUrl: url);
  }

  return null;
}

String _deleteAccountErrorMessage(AppLocalizations l10n, AuthFailure failure) {
  return switch (failure.code) {
    AuthFailureCode.rateLimited => l10n.authDeleteAccountRateLimited,
    AuthFailureCode.sessionRevoked => l10n.authDeleteAccountSessionExpired,
    _ => l10n.authDeleteAccountFailed,
  };
}

class _DeleteAccountConfirmContent extends StatelessWidget {
  const _DeleteAccountConfirmContent({
    required this.l10n,
    required this.storeNotice,
  });

  final AppLocalizations l10n;
  final _StoreNotice? storeNotice;

  Future<void> _openStoreSubscriptions(BuildContext context, String url) async {
    try {
      await launchPayUrl(url);
    } on Object catch (e, st) {
      _log.warning('failed to open subscription management URL', e, st);
      if (!context.mounted) return;
      AppNotice.error(context, l10n.authDeleteAccountSubscriptionLinkFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final notice = storeNotice;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.authDeleteAccountConfirmMessage,
          style: tt.bodyMedium?.copyWith(color: t.ink2, height: 1.45),
        ),
        if (notice != null) ...[
          SizedBox(height: t.space12),
          DecoratedBox(
            decoration: BoxDecoration(
              color: t.sunk,
              borderRadius: BorderRadius.circular(t.radiusMd),
              border: Border.all(color: t.line),
            ),
            child: Padding(
              padding: EdgeInsets.all(t.space12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    notice.kind == _StoreNoticeKind.apple
                        ? l10n.authDeleteAccountAppleSubscriptionNote
                        : l10n.authDeleteAccountGooglePlaySubscriptionNote,
                    style: tt.bodySmall?.copyWith(color: t.ink2, height: 1.4),
                  ),
                  SizedBox(height: t.space8),
                  EnjoyButton.ghost(
                    size: EnjoyButtonSize.small,
                    icon: EnjoyIcons.openExternal,
                    onPressed: () => unawaited(
                      _openStoreSubscriptions(context, notice.manageUrl),
                    ),
                    child: Text(
                      notice.kind == _StoreNoticeKind.apple
                          ? l10n.authDeleteAccountManageAppleSubscription
                          : l10n.authDeleteAccountManageGooglePlaySubscription,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
