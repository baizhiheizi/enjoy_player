/// Backend verification for a single store purchase: ownership checks,
/// deferred [DeferredIapPurchaseQueue] retention, dedupe, backend verify,
/// and `completePurchase` only after a successful backend response. The
/// verifier never mutates notifier state; it returns an outcome and the
/// controller applies reconciliation, notices, and busy clearing.
library;

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:logging/logging.dart';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/features/subscription/application/deferred_iap_purchase_queue.dart';
import 'package:enjoy_player/features/subscription/application/store_iap_purchase_helpers.dart';
import 'package:enjoy_player/features/subscription/data/iap_repository.dart';
import 'package:enjoy_player/features/subscription/data/store_iap_client.dart';
import 'package:enjoy_player/features/subscription/domain/iap_catalog.dart';
import 'package:enjoy_player/features/subscription/domain/iap_verify_result.dart';

final Logger _log = logNamed('subscription.iap');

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

/// The dependency seam between [StorePurchaseVerifier] and the owning
/// controller: closures over live reads, never a raw `Ref`.
final class StorePurchaseVerifierScope {
  const StorePurchaseVerifierScope({
    required this.isMounted,
    required this.signedInUserId,
    required this.expectedTokenFor,
    required this.queue,
    required this.readIapRepository,
    required this.readStoreClient,
  });

  final bool Function() isMounted;
  final Future<String?> Function() signedInUserId;
  final Future<String?> Function(String userId) expectedTokenFor;
  final DeferredIapPurchaseQueue queue;
  final IapRepository Function() readIapRepository;
  final StoreIapClient Function() readStoreClient;
}

final class StorePurchaseVerifier {
  StorePurchaseVerifier({required this.scope});

  final StorePurchaseVerifierScope scope;

  Future<StorePurchaseVerificationOutcome> verify(
    PurchaseDetails purchase,
  ) async {
    try {
      final userId = await scope.signedInUserId();
      final expectedToken = userId != null
          ? await scope.expectedTokenFor(userId)
          : null;
      final key = iapPurchaseKey(purchase);
      if (userId == null || expectedToken == null) {
        scope.queue.defer(key, purchase);
        return const StorePurchaseDeferred();
      }

      final txToken = iapTransactionAccountToken(purchase);
      if (txToken != null &&
          txToken.isNotEmpty &&
          txToken.toLowerCase() != expectedToken.toLowerCase()) {
        _log.warning('deferring IAP transaction bound to a different account');
        scope.queue.defer(key, purchase);
        return const StorePurchaseOwnerMismatchDeferred();
      }

      if (!scope.queue.tryBeginVerifying(key)) {
        return const StorePurchaseDuplicateSkipped();
      }
      scope.queue.remove(key);
      try {
        final result = await _verifyWithBackend(purchase);
        if (!scope.isMounted()) {
          return const StorePurchaseUnmounted();
        }
        if (purchase.pendingCompletePurchase) {
          await _safeCompletePurchase(purchase);
        }
        final currentUserId = await scope.signedInUserId();
        if (!scope.isMounted() || currentUserId != userId) {
          return const StorePurchaseUserChanged();
        }
        return StorePurchaseVerified(result: result, userId: userId);
      } finally {
        scope.queue.endVerifying(key);
      }
    } catch (e, st) {
      return StorePurchaseFailed(error: e, stackTrace: st);
    }
  }

  Future<IapVerifyResult> _verifyWithBackend(PurchaseDetails purchase) {
    final token = purchase.verificationData.serverVerificationData;
    final repo = scope.readIapRepository();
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
      await scope.readStoreClient().completePurchase(purchase);
    } catch (e, st) {
      _log.warning('completePurchase threw after backend 200', e, st);
    }
  }
}
