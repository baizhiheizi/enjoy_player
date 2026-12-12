/// StoreKit 2 and Google Play purchase orchestration and stream observer.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:logging/logging.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/ids/enjoy_ids.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/platform/subscription_purchase_capability.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/credits/application/credits_summary_provider.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/subscription/application/tier_reconcile_provider.dart';
import 'package:enjoy_player/features/subscription/data/iap_repository.dart';
import 'package:enjoy_player/features/subscription/data/store_iap_client.dart';
import 'package:enjoy_player/features/subscription/domain/iap_catalog.dart';
import 'package:enjoy_player/features/subscription/domain/iap_verify_result.dart';

part 'store_iap_controller.g.dart';

final Logger _log = logNamed('subscription.iap');

enum StoreIapNoticeKind {
  subscriptionActivated,
  creditsGranted,
  restored,
  stripeConflict,
  error,
}

class StoreIapNotice {
  const StoreIapNotice({
    required this.id,
    required this.kind,
    this.creditsGranted,
    this.message,
  });

  final int id;
  final StoreIapNoticeKind kind;
  final int? creditsGranted;
  final String? message;
}

class StoreIapState {
  const StoreIapState({
    this.started = false,
    this.available = false,
    this.busy = false,
    this.notice,
  });

  final bool started;
  final bool available;
  final bool busy;
  final StoreIapNotice? notice;

  StoreIapState copyWith({
    bool? started,
    bool? available,
    bool? busy,
    StoreIapNotice? notice,
  }) {
    return StoreIapState(
      started: started ?? this.started,
      available: available ?? this.available,
      busy: busy ?? this.busy,
      notice: notice ?? this.notice,
    );
  }
}

@Riverpod(keepAlive: true)
StoreIapClient storeIapClient(Ref ref) => FlutterStoreIapClient();

@Riverpod(keepAlive: false)
Future<Map<String, ProductDetails>> storeProducts(Ref ref) async {
  if (resolvePurchaseChannel() != PurchaseChannel.storeIap) {
    return const <String, ProductDetails>{};
  }
  final client = ref.watch(storeIapClientProvider);
  final available = await client.isAvailable();
  if (!available) {
    return const <String, ProductDetails>{};
  }
  final response = await client.queryProductDetails(kIapAllProductIds);
  if (response.error != null) {
    throw StateError(response.error!.message);
  }
  final map = <String, ProductDetails>{};
  for (final product in response.productDetails) {
    map.putIfAbsent(product.id, () => product);
  }
  return map;
}

@Riverpod(keepAlive: true)
class StoreIapCtrl extends _$StoreIapCtrl {
  StreamSubscription<List<PurchaseDetails>>? _purchaseSub;
  final Set<String> _verifyingKeys = <String>{};
  int _noticeCounter = 0;

  @override
  StoreIapState build() {
    ref.onDispose(() {
      unawaited(_purchaseSub?.cancel());
      _purchaseSub = null;
    });
    return const StoreIapState();
  }

  StoreIapClient get _client => ref.read(storeIapClientProvider);
  IapRepository get _repo => ref.read(iapRepositoryProvider);

  Future<void> ensureStarted() async {
    if (resolvePurchaseChannel() != PurchaseChannel.storeIap) return;
    if (state.started) return;
    final available = await _client.isAvailable();
    if (!ref.mounted) return;
    if (!available) {
      state = state.copyWith(started: true, available: false);
      return;
    }
    _purchaseSub ??= _client.purchaseStream.listen(
      (purchases) => unawaited(handlePurchaseUpdates(purchases)),
      onError: (Object error, StackTrace stackTrace) {
        _log.warning('purchaseStream error', error, stackTrace);
        _emitNotice(StoreIapNoticeKind.error, message: error.toString());
      },
    );
    state = state.copyWith(started: true, available: true);
  }

  Future<bool> purchaseSubscription({required ProductDetails product}) async {
    if (resolvePurchaseChannel() != PurchaseChannel.storeIap) return false;
    final userId = await _signedInUserId();
    if (userId == null) {
      throw StateError('sign_in_required');
    }
    final status = ref.read(subscriptionStatusProvider).valueOrNull;
    if (status != null &&
        status.hasActiveAutoRenewPlan &&
        !status.isStoreManaged) {
      _emitNotice(StoreIapNoticeKind.stripeConflict);
      throw const SubscriptionConflictFailure('stripe_active');
    }

    await ensureStarted();
    state = state.copyWith(busy: true);
    try {
      final accountToken = enjoyIapAccountToken(userId);
      final oldSubscription = defaultTargetPlatform == TargetPlatform.android
          ? await _client.findActiveGooglePlaySubscription(
              applicationUserName: accountToken,
            )
          : null;
      final replacementMode =
          oldSubscription != null && oldSubscription.productID != product.id
          ? _replacementModeForSwitch(
              oldProductId: oldSubscription.productID,
              newProductId: product.id,
            )
          : null;
      final effectiveOld =
          oldSubscription != null && oldSubscription.productID != product.id
          ? oldSubscription
          : null;
      final launched = await _client.buySubscription(
        productDetails: product,
        applicationUserName: accountToken,
        oldSubscription: effectiveOld,
        replacementMode: replacementMode,
      );
      if (!launched && ref.mounted) {
        state = state.copyWith(busy: false);
      }
      return launched;
    } catch (e, st) {
      _log.warning('purchaseSubscription failed', e, st);
      if (ref.mounted) {
        state = state.copyWith(busy: false);
        _emitFailureNotice(e);
      }
      rethrow;
    }
  }

  Future<bool> purchaseConsumable({required ProductDetails product}) async {
    if (resolvePurchaseChannel() != PurchaseChannel.storeIap) return false;
    final userId = await _signedInUserId();
    if (userId == null) {
      throw StateError('sign_in_required');
    }
    await ensureStarted();
    state = state.copyWith(busy: true);
    try {
      final accountToken = enjoyIapAccountToken(userId);
      final launched = await _client.buyConsumable(
        productDetails: product,
        applicationUserName: accountToken,
      );
      if (!launched && ref.mounted) {
        state = state.copyWith(busy: false);
      }
      return launched;
    } catch (e, st) {
      _log.warning('purchaseConsumable failed', e, st);
      if (ref.mounted) {
        state = state.copyWith(busy: false);
        _emitFailureNotice(e);
      }
      rethrow;
    }
  }

  Future<void> restorePurchases() async {
    if (resolvePurchaseChannel() != PurchaseChannel.storeIap) return;
    await ensureStarted();
    state = state.copyWith(busy: true);
    try {
      final userId = await _signedInUserId();
      await _client.restorePurchases(
        applicationUserName: userId != null
            ? enjoyIapAccountToken(userId)
            : null,
      );
      if (ref.mounted) {
        state = state.copyWith(busy: false);
      }
    } catch (e, st) {
      _log.warning('restorePurchases failed', e, st);
      if (ref.mounted) {
        state = state.copyWith(busy: false);
        _emitFailureNotice(e);
      }
      rethrow;
    }
  }

  @visibleForTesting
  Future<void> handlePurchaseUpdates(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      if (purchase.productID.isEmpty) continue;
      switch (purchase.status) {
        case PurchaseStatus.pending:
          if (ref.mounted) {
            state = state.copyWith(busy: false);
          }
        case PurchaseStatus.canceled:
          if (ref.mounted) {
            state = state.copyWith(busy: false);
          }
        case PurchaseStatus.error:
          _log.warning('store purchase error: ${purchase.error?.message}');
          if (ref.mounted) {
            state = state.copyWith(busy: false);
            _emitNotice(
              StoreIapNoticeKind.error,
              message: purchase.error?.message,
            );
          }
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await _verifyAndComplete(purchase);
      }
    }
  }

  Future<void> _verifyAndComplete(PurchaseDetails purchase) async {
    if (await _signedInUserId() == null) return;
    final key =
        '${purchase.productID}:${purchase.purchaseID ?? purchase.verificationData.serverVerificationData}';
    if (!_verifyingKeys.add(key)) return;
    try {
      final result = await _verifyWithBackend(purchase);
      if (!ref.mounted) return;
      if (purchase.pendingCompletePurchase) {
        await _safeCompletePurchase(purchase);
      }
      if (!ref.mounted) return;
      if (result.isSubscription) {
        await ref
            .read(tierReconcileCtrlProvider.notifier)
            .reconcile(eager: true);
        ref.invalidate(creditsSummaryProvider);
      } else {
        ref.invalidate(creditsSummaryProvider);
        await ref.read(tierReconcileCtrlProvider.notifier).reconcile();
      }
      if (!ref.mounted) return;
      state = state.copyWith(busy: false);
      if (purchase.status == PurchaseStatus.restored) {
        _emitNotice(StoreIapNoticeKind.restored);
      } else if (result.isConsumable) {
        _emitNotice(
          StoreIapNoticeKind.creditsGranted,
          creditsGranted: result.creditsGranted,
        );
      } else {
        _emitNotice(StoreIapNoticeKind.subscriptionActivated);
      }
    } catch (e, st) {
      _log.warning('IAP backend verification failed', e, st);
      if (ref.mounted) {
        state = state.copyWith(busy: false);
        _emitFailureNotice(e);
      }
    } finally {
      _verifyingKeys.remove(key);
    }
  }

  Future<IapVerifyResult> _verifyWithBackend(PurchaseDetails purchase) {
    final token = purchase.verificationData.serverVerificationData;
    if (defaultTargetPlatform == TargetPlatform.android) {
      return _repo.verifyGooglePlay(
        productId: purchase.productID,
        purchaseToken: token,
        kind: iapKindForProductId(purchase.productID),
      );
    }
    return _repo.verifyApple(
      signedTransaction: token,
      transactionId: purchase.purchaseID,
      productId: purchase.productID,
    );
  }

  Future<void> _safeCompletePurchase(PurchaseDetails purchase) async {
    try {
      await _client.completePurchase(purchase);
    } catch (e, st) {
      _log.warning('completePurchase threw after backend 200', e, st);
    }
  }

  Future<String?> _signedInUserId() async {
    final auth =
        ref.read(authCtrlProvider).valueOrNull ??
        await ref.read(authCtrlProvider.future);
    return auth is AuthSignedIn ? auth.profile.id : null;
  }

  void _emitFailureNotice(Object error) {
    if (error is SubscriptionConflictFailure) {
      _emitNotice(StoreIapNoticeKind.stripeConflict, message: error.message);
      return;
    }
    if (error is AppFailure) {
      _emitNotice(StoreIapNoticeKind.error, message: error.message);
      return;
    }
    _emitNotice(StoreIapNoticeKind.error, message: error.toString());
  }

  void _emitNotice(
    StoreIapNoticeKind kind, {
    int? creditsGranted,
    String? message,
  }) {
    _noticeCounter++;
    state = state.copyWith(
      notice: StoreIapNotice(
        id: _noticeCounter,
        kind: kind,
        creditsGranted: creditsGranted,
        message: message,
      ),
    );
  }
}

ReplacementMode _replacementModeForSwitch({
  required String oldProductId,
  required String newProductId,
}) {
  final oldSku = iapSubscriptionSkuById(oldProductId);
  final newSku = iapSubscriptionSkuById(newProductId);
  if (oldSku?.tier == SubscriptionTier.pro &&
      newSku?.tier == SubscriptionTier.lite) {
    return ReplacementMode.deferred;
  }
  return ReplacementMode.withTimeProration;
}
