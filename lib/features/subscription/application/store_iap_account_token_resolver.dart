/// Per-account store IAP token cache and epoch-guarded resolution: an
/// account switch bumps the epoch, clears the cache, and wakes in-flight
/// resolutions so a stale resolution never binds to the new account.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';

String? iapUserIdFromAuth(AuthState? auth) {
  if (auth is! AuthSignedIn) return null;
  final trimmed = auth.profile.id.trim();
  return trimmed.isEmpty ? null : trimmed;
}

/// The dependency seam between [StoreIapAccountTokenResolver] and the owning
/// controller: closures over live auth/status reads, never a raw `Ref`.
final class StoreIapAccountTokenScope {
  const StoreIapAccountTokenScope({
    required this.isMounted,
    required this.readAuthValue,
    required this.readAuthFuture,
    required this.readStatusSnapshot,
    required this.readStatusFuture,
    required this.readActiveUserId,
  });

  final bool Function() isMounted;
  final AuthState? Function() readAuthValue;
  final Future<AuthState> Function() readAuthFuture;
  final AsyncValue<SubscriptionStatus> Function() readStatusSnapshot;
  final Future<SubscriptionStatus> Function() readStatusFuture;
  final String? Function() readActiveUserId;
}

final class StoreIapAccountTokenResolver {
  StoreIapAccountTokenResolver({required this.scope});

  final StoreIapAccountTokenScope scope;

  String? _cachedTokenUserId;
  String? _cachedAccountToken;
  int _tokenEpoch = 0;
  Completer<void> _epochCancel = Completer<void>();

  void onAccountChanged() {
    _tokenEpoch++;
    if (!_epochCancel.isCompleted) {
      _epochCancel.complete();
    }
    _epochCancel = Completer<void>();
    _cachedTokenUserId = null;
    _cachedAccountToken = null;
  }

  void warmForCurrentUser() {
    if (_tokenEpoch > 0) return;
    final userId = iapUserIdFromAuth(scope.readAuthValue());
    if (userId == null || scope.readActiveUserId() != userId) return;
    final statusAsync = scope.readStatusSnapshot();
    if (statusAsync case AsyncData(:final value) when !statusAsync.isLoading) {
      final token = value.iapAccountToken?.trim();
      if (token != null && token.isNotEmpty) {
        _cachedTokenUserId = userId;
        _cachedAccountToken = token;
      }
    }
  }

  Future<String> requireToken() async {
    final userId = await signedInUserId();
    if (userId == null) {
      throw StateError('sign_in_required');
    }
    final accountToken = await resolve(userId);
    if (accountToken == null) {
      throw StateError('iap_account_token_unavailable');
    }
    return accountToken;
  }

  Future<String?> signedInUserId() async {
    try {
      final auth = scope.readAuthValue() ?? await scope.readAuthFuture();
      return iapUserIdFromAuth(auth);
    } catch (_) {
      return null;
    }
  }

  Future<String?> resolve(String userId) async {
    if (_cachedTokenUserId == userId && _cachedAccountToken != null) {
      return _cachedAccountToken;
    }
    final epoch = _tokenEpoch;
    final cancelFuture = _epochCancel.future;
    try {
      final status = await Future.any<SubscriptionStatus?>(
        <Future<SubscriptionStatus?>>[
          scope.readStatusFuture(),
          cancelFuture.then((_) => null),
        ],
      );
      if (!scope.isMounted() || epoch != _tokenEpoch || status == null) {
        return null;
      }
      final currentUserId = await signedInUserId();
      if (!scope.isMounted() ||
          epoch != _tokenEpoch ||
          currentUserId != userId) {
        return null;
      }
      final token = status.iapAccountToken?.trim();
      if (token == null || token.isEmpty) return null;
      _cachedTokenUserId = userId;
      _cachedAccountToken = token;
      return token;
    } catch (_) {
      return null;
    }
  }
}
