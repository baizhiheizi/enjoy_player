/// Fetches live subscription status from Enjoy API.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/riverpod/app_retry_policy.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/subscription/data/subscription_repository.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_tier.dart';

part 'subscription_status_provider.g.dart';

const _signedOutSubscriptionStatus = SubscriptionStatus(
  subscriptionActive: false,
  subscriptionTier: SubscriptionTier.free,
);

@Riverpod(keepAlive: true, retry: noProviderRetry)
Future<SubscriptionStatus> subscriptionStatus(Ref ref) async {
  final userId = ref.watch(accountSessionCtrlProvider.select((s) => s.userId));
  if (userId == null) {
    return _signedOutSubscriptionStatus;
  }
  final repo = ref.watch(subscriptionRepositoryProvider);
  return repo.getStatus();
}

/// Session-scoped view of [subscriptionStatusProvider] that strips prior-user
/// data during reloads and errors after an account switch while preserving
/// same-user refresh continuity.
@Riverpod(keepAlive: true)
class SubscriptionStatusView extends _$SubscriptionStatusView {
  String? _lastResolvedUserId;

  @override
  AsyncValue<SubscriptionStatus> build() {
    final userId = ref.watch(
      accountSessionCtrlProvider.select((s) => s.userId),
    );
    final async = ref.watch(subscriptionStatusProvider);
    if (!async.isLoading && !async.hasError && async.hasValue) {
      _lastResolvedUserId = userId;
      return async;
    }
    if (_lastResolvedUserId == userId) {
      return async;
    }
    return async.unwrapPrevious();
  }
}
