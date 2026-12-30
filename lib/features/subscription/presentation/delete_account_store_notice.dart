/// Store subscription management notice resolver for account deletion dialogs.
library;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;

import 'package:enjoy_player/core/application/app_links.dart';
import 'package:enjoy_player/core/release/distribution_channel.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/delete_account_flow.dart';
import 'package:enjoy_player/features/subscription/application/membership_actions.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';

/// Resolves an Apple / Google Play management notice for [status], if any.
DeleteAccountStoreNotice? resolveDeleteAccountStoreNotice(
  SubscriptionStatus? status,
) {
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
    return DeleteAccountStoreNotice(
      kind: DeleteAccountStoreNoticeKind.apple,
      manageUrl: url,
    );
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
    return DeleteAccountStoreNotice(
      kind: DeleteAccountStoreNoticeKind.googlePlay,
      manageUrl: url,
    );
  }

  return null;
}
