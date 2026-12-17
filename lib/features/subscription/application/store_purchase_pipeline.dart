/// Account-bound store IAP token cache, deferred purchase queue, and backend
/// verification pipeline.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:logging/logging.dart';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/subscription/application/store_iap_purchase_helpers.dart';
import 'package:enjoy_player/features/subscription/data/iap_repository.dart';
import 'package:enjoy_player/features/subscription/data/store_iap_client.dart';
import 'package:enjoy_player/features/subscription/domain/iap_catalog.dart';
import 'package:enjoy_player/features/subscription/domain/iap_verify_result.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';

final Logger _log = logNamed('subscription.iap');

String? iapUserIdFromAuth(AuthState? auth) {
  if (auth is! AuthSignedIn) return null;
  final trimmed = auth.profile.id.trim();
  return trimmed.isEmpty ? null : trimmed;
}

sealed class StorePurchaseVerificationOutcome {
  const StorePurchaseVerificationOutcome();
}

final class StorePurchaseVerified extends StorePurchaseVerificationOutcome {
  const StorePurchaseVerified({required this.result, required this.userId});

  final IapVerifyResult result;
  final String userId;
}

final class StorePurchaseDeferred extends StorePurchaseVerificationOutcome {
  const StorePurchaseDeferred();
}

final class StorePurchaseOwnerMismatchDeferred
    extends StorePurchaseVerificationOutcome {
  const StorePurchaseOwnerMismatchDeferred();
}

final class StorePurchaseDuplicateSkipped
    extends StorePurchaseVerificationOutcome {
  const StorePurchaseDuplicateSkipped();
}

final class StorePurchaseUnmounted extends StorePurchaseVerificationOutcome {
  const StorePurchaseUnmounted();
}

final class StorePurchaseUserChanged extends StorePurchaseVerificationOutcome {
  const StorePurchaseUserChanged();
}

final class StorePurchaseFailed extends StorePurchaseVerificationOutcome {
  const StorePurchaseFailed({required this.error, required this.stackTrace});

  final Object error;
  final StackTrace stackTrace;
}

/// Owns per-account store IAP token caching, deferred purchase retention/replay,
/// verification deduplication, backend verification, and `completePurchase`.
final class StorePurchasePipeline {
  StorePurchasePipeline({
    required this._isMounted,
    required this._readUserId,
    required this._readStatusFuture,
    required this._readIapRepository,
    required this._readStoreClient,
  });

  final bool Function() _isMounted;
  final Future<String?> Function() _readUserId;
  final Future<SubscriptionStatus> Function() _readStatusFuture;
  final IapRepository Function() _readIapRepository;
  final StoreIapClient Function() _readStoreClient;

  String? _cachedTokenUserId;
  String? _cachedAccountToken;
  int _tokenEpoch = 0;
  Completer<void> _epochCancel = Completer<void>();

  final Set<String> _verifyingKeys = <String>{};
  final Map<String, PurchaseDetails> _deferredPurchases =
      <String, PurchaseDetails>{};
  bool _replayingDeferred = false;
  bool _replayRequested = false;

  bool get hasDeferred => _deferredPurchases.isNotEmpty;

  bool get isVerifyingEmpty => _verifyingKeys.isEmpty;

  void onAccountChanged() {
    _tokenEpoch++;
    if (!_epochCancel.isCompleted) {
      _epochCancel.complete();
    }
    _epochCancel = Completer<void>();
    _cachedTokenUserId = null;
    _cachedAccountToken = null;
  }

  void warmAccountToken({
    required String? userId,
    required AsyncValue<SubscriptionStatus> statusAsync,
  }) {
    if (_tokenEpoch > 0 || userId == null || userId.isEmpty) return;
    if (statusAsync case AsyncData(:final value) when !statusAsync.isLoading) {
      final token = value.iapAccountToken?.trim();
      if (token != null && token.isNotEmpty) {
        _cachedTokenUserId = userId;
        _cachedAccountToken = token;
      }
    }
  }

  Future<String> requireAccountToken() async {
    final userId = await _safeReadUserId();
    if (userId == null) {
      throw StateError('sign_in_required');
    }
    final accountToken = await _resolveAccountToken(userId);
    if (accountToken == null) {
      throw StateError('iap_account_token_unavailable');
    }
    return accountToken;
  }

  Future<StorePurchaseVerificationOutcome> verifyPurchase(
    PurchaseDetails purchase,
  ) async {
    try {
      final userId = await _safeReadUserId();
      final expectedToken = userId != null
          ? await _resolveAccountToken(userId)
          : null;
      final key = iapPurchaseKey(purchase);
      if (userId == null || expectedToken == null) {
        _deferredPurchases[key] = purchase;
        return const StorePurchaseDeferred();
      }

      final txToken = iapTransactionAccountToken(purchase);
      if (txToken != null &&
          txToken.isNotEmpty &&
          txToken.toLowerCase() != expectedToken.toLowerCase()) {
        _log.warning('deferring IAP transaction bound to a different account');
        _deferredPurchases[key] = purchase;
        return const StorePurchaseOwnerMismatchDeferred();
      }

      if (!_verifyingKeys.add(key)) {
        return const StorePurchaseDuplicateSkipped();
      }
      _deferredPurchases.remove(key);
      try {
        final result = await _verifyWithBackend(purchase);
        if (!_isMounted()) {
          return const StorePurchaseUnmounted();
        }
        if (purchase.pendingCompletePurchase) {
          await _safeCompletePurchase(purchase);
        }
        final currentUserId = await _safeReadUserId();
        if (!_isMounted() || currentUserId != userId) {
          return const StorePurchaseUserChanged();
        }
        return StorePurchaseVerified(result: result, userId: userId);
      } finally {
        _verifyingKeys.remove(key);
      }
    } catch (e, st) {
      return StorePurchaseFailed(error: e, stackTrace: st);
    }
  }

  Future<void> replayDeferred(
    Future<void> Function(List<PurchaseDetails> purchases) handler,
  ) async {
    if (_replayingDeferred) {
      _replayRequested = true;
      return;
    }
    _replayingDeferred = true;
    try {
      do {
        _replayRequested = false;
        final userId = await _safeReadUserId();
        if (!_isMounted() || userId == null || _deferredPurchases.isEmpty) {
          break;
        }
        final pending = _deferredPurchases.values.toList(growable: false);
        await handler(pending);
      } while (_replayRequested &&
          _isMounted() &&
          _deferredPurchases.isNotEmpty);
    } finally {
      _replayingDeferred = false;
    }
  }

  Future<String?> _safeReadUserId() async {
    try {
      final userId = (await _readUserId())?.trim();
      return userId == null || userId.isEmpty ? null : userId;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _resolveAccountToken(String userId) async {
    if (_cachedTokenUserId == userId && _cachedAccountToken != null) {
      return _cachedAccountToken;
    }
    final epoch = _tokenEpoch;
    final cancelFuture = _epochCancel.future;
    try {
      final status = await Future.any<SubscriptionStatus?>(
        <Future<SubscriptionStatus?>>[
          _readStatusFuture(),
          cancelFuture.then((_) => null),
        ],
      );
      if (!_isMounted() || epoch != _tokenEpoch || status == null) {
        return null;
      }
      final currentUserId = await _safeReadUserId();
      if (!_isMounted() || epoch != _tokenEpoch || currentUserId != userId) {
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

  Future<IapVerifyResult> _verifyWithBackend(PurchaseDetails purchase) {
    final token = purchase.verificationData.serverVerificationData;
    final repo = _readIapRepository();
    if (defaultTargetPlatform == TargetPlatform.android) {
      return repo.verifyGooglePlay(
        productId: purchase.productID,
        purchaseToken: token,
        kind: iapKindForProductId(purchase.productID),
      );
    }
    return repo.verifyApple(
      signedTransaction: token,
      transactionId: purchase.purchaseID,
      productId: purchase.productID,
    );
  }

  Future<void> _safeCompletePurchase(PurchaseDetails purchase) async {
    try {
      await _readStoreClient().completePurchase(purchase);
    } catch (e, st) {
      _log.warning('completePurchase threw after backend 200', e, st);
    }
  }
}
