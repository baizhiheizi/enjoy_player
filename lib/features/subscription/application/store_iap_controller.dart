/// StoreKit 2 and Google Play purchase orchestration and stream observer.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:logging/logging.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/errors/app_failure.dart';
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
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';

part 'store_iap_controller.g.dart';

final Logger _log = logNamed('subscription.iap');

enum StoreIapNoticeKind {
  subscriptionActivated,
  creditsGranted,
  restored,
  restoreEmpty,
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
    bool clearNotice = false,
  }) {
    return StoreIapState(
      started: started ?? this.started,
      available: available ?? this.available,
      busy: busy ?? this.busy,
      notice: clearNotice ? null : (notice ?? this.notice),
    );
  }
}

class _RestoreSession {
  int seenUpdates = 0;
  int verifiedCount = 0;
  bool sawError = false;
  bool cancelled = false;
  final Completer<void> firstUpdate = Completer<void>();
  final List<Future<void>> inFlight = <Future<void>>[];

  void noteUpdate() {
    seenUpdates++;
    if (!firstUpdate.isCompleted) {
      firstUpdate.complete();
    }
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
  final Map<String, PurchaseDetails> _deferredPurchases =
      <String, PurchaseDetails>{};
  _RestoreSession? _activeRestore;
  String? _activeUserId;
  String? _cachedTokenUserId;
  String? _cachedAccountToken;
  int _tokenEpoch = 0;
  Completer<void> _epochCancel = Completer<void>();
  bool _replayingDeferred = false;
  bool _replayRequested = false;
  int _noticeCounter = 0;

  @visibleForTesting
  Duration restoreSettleDuration = const Duration(milliseconds: 250);

  @override
  StoreIapState build() {
    _activeUserId = _extractUserId(ref.read(authCtrlProvider).valueOrNull);
    ref.listen<AsyncValue<AuthState>>(authCtrlProvider, (_, next) {
      if (next.isLoading && !next.hasValue) return;
      final nextUserId = _extractUserId(next.valueOrNull);
      if (nextUserId == _activeUserId) return;
      _activeUserId = nextUserId;
      _tokenEpoch++;
      if (!_epochCancel.isCompleted) {
        _epochCancel.complete();
      }
      _epochCancel = Completer<void>();
      _cachedTokenUserId = null;
      _cachedAccountToken = null;
      ref.invalidate(subscriptionStatusProvider);
      _cancelActiveRestore();
      state = state.copyWith(busy: false, clearNotice: true);
      if (nextUserId != null && _deferredPurchases.isNotEmpty) {
        unawaited(_replayDeferredPurchases());
      }
    });
    ref.onDispose(() {
      _cancelActiveRestore();
      unawaited(_purchaseSub?.cancel());
      _purchaseSub = null;
    });
    return const StoreIapState();
  }

  StoreIapClient get _client => ref.read(storeIapClientProvider);
  IapRepository get _repo => ref.read(iapRepositoryProvider);

  Future<void> ensureStarted() async {
    if (resolvePurchaseChannel() != PurchaseChannel.storeIap) return;
    if (state.started && state.available) {
      if (_deferredPurchases.isNotEmpty) {
        unawaited(_replayDeferredPurchases());
      }
      return;
    }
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
    _warmAccountTokenForCurrentUser();
    if (_deferredPurchases.isNotEmpty) {
      unawaited(_replayDeferredPurchases());
    }
  }

  void _warmAccountTokenForCurrentUser() {
    if (_tokenEpoch > 0) return;
    final userId = _extractUserId(ref.read(authCtrlProvider).valueOrNull);
    if (userId == null || _activeUserId != userId) return;
    final statusAsync = ref.read(subscriptionStatusProvider);
    if (statusAsync case AsyncData(:final value) when !statusAsync.isLoading) {
      final token = value.iapAccountToken?.trim();
      if (token != null && token.isNotEmpty) {
        _cachedTokenUserId = userId;
        _cachedAccountToken = token;
      }
    }
  }

  Future<bool> purchaseSubscription({required ProductDetails product}) async {
    if (resolvePurchaseChannel() != PurchaseChannel.storeIap) return false;
    final userId = await _signedInUserId();
    if (userId == null) {
      throw StateError('sign_in_required');
    }
    final accountToken = await _resolveIapAccountToken(userId);
    if (accountToken == null) {
      throw StateError('iap_account_token_unavailable');
    }
    final status = ref.read(subscriptionStatusProvider).valueOrNull;
    if (status != null &&
        status.hasActiveAutoRenewPlan &&
        !status.isStoreManaged) {
      throw const SubscriptionConflictFailure('');
    }

    await ensureStarted();
    state = state.copyWith(busy: true);
    try {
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
      if (!launched) {
        throw StateError('store_purchase_launch_failed');
      }
      return true;
    } catch (e, st) {
      _log.warning('purchaseSubscription failed', e, st);
      if (ref.mounted) {
        state = state.copyWith(busy: false);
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
    final accountToken = await _resolveIapAccountToken(userId);
    if (accountToken == null) {
      throw StateError('iap_account_token_unavailable');
    }
    await ensureStarted();
    state = state.copyWith(busy: true);
    try {
      final launched = await _client.buyConsumable(
        productDetails: product,
        applicationUserName: accountToken,
      );
      if (!launched) {
        throw StateError('store_purchase_launch_failed');
      }
      return true;
    } catch (e, st) {
      _log.warning('purchaseConsumable failed', e, st);
      if (ref.mounted) {
        state = state.copyWith(busy: false);
      }
      rethrow;
    }
  }

  Future<void> restorePurchases() async {
    if (resolvePurchaseChannel() != PurchaseChannel.storeIap) return;
    final userId = await _signedInUserId();
    if (userId == null) {
      throw StateError('sign_in_required');
    }
    final accountToken = await _resolveIapAccountToken(userId);
    if (accountToken == null) {
      throw StateError('iap_account_token_unavailable');
    }
    await ensureStarted();
    final session = _RestoreSession();
    _activeRestore = session;
    state = state.copyWith(busy: true);
    var launchFailed = false;
    try {
      await _client.restorePurchases(applicationUserName: accountToken);
      if (!session.cancelled && session.seenUpdates == 0) {
        await Future.any<void>(<Future<void>>[
          session.firstUpdate.future,
          Future<void>.delayed(restoreSettleDuration),
        ]);
      }
      while (!session.cancelled && session.inFlight.isNotEmpty) {
        final batch = List<Future<void>>.of(session.inFlight);
        session.inFlight.clear();
        await Future.wait(batch);
      }
    } catch (e, st) {
      launchFailed = true;
      _log.warning('restorePurchases failed', e, st);
      rethrow;
    } finally {
      if (identical(_activeRestore, session)) {
        _activeRestore = null;
      }
      if (ref.mounted && !session.cancelled) {
        state = state.copyWith(busy: false);
        if (!launchFailed && session.verifiedCount == 0 && !session.sawError) {
          _emitNotice(StoreIapNoticeKind.restoreEmpty);
        }
      }
    }
  }

  @visibleForTesting
  Future<void> handlePurchaseUpdates(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      if (purchase.productID.isEmpty) continue;
      _activeRestore?.noteUpdate();
      try {
        switch (purchase.status) {
          case PurchaseStatus.pending:
          case PurchaseStatus.canceled:
            if (ref.mounted && _activeRestore == null) {
              state = state.copyWith(busy: false);
            }
          case PurchaseStatus.error:
            _log.warning('store purchase error: ${purchase.error?.message}');
            _activeRestore?.sawError = true;
            if (ref.mounted) {
              if (_activeRestore == null) {
                state = state.copyWith(busy: false);
              }
              _emitNotice(
                StoreIapNoticeKind.error,
                message: purchase.error?.message,
              );
            }
          case PurchaseStatus.purchased:
          case PurchaseStatus.restored:
            final verifyFuture = _verifyAndComplete(purchase);
            _activeRestore?.inFlight.add(verifyFuture);
            await verifyFuture;
        }
      } catch (e, st) {
        _log.warning('handlePurchaseUpdates failed', e, st);
        _activeRestore?.sawError = true;
        if (ref.mounted) {
          if (_activeRestore == null) {
            state = state.copyWith(busy: false);
          }
          _emitFailureNotice(e);
        }
      }
    }
  }

  Future<void> _replayDeferredPurchases() async {
    if (_replayingDeferred) {
      _replayRequested = true;
      return;
    }
    _replayingDeferred = true;
    try {
      do {
        _replayRequested = false;
        final userId = await _signedInUserId();
        if (!ref.mounted || userId == null || _deferredPurchases.isEmpty) {
          break;
        }
        final pending = _deferredPurchases.values.toList(growable: false);
        await handlePurchaseUpdates(pending);
      } while (_replayRequested &&
          ref.mounted &&
          _deferredPurchases.isNotEmpty);
    } finally {
      _replayingDeferred = false;
    }
  }

  Future<void> _verifyAndComplete(PurchaseDetails purchase) async {
    final restore = _activeRestore;
    try {
      final userId = await _signedInUserId();
      final expectedToken = userId != null
          ? await _resolveIapAccountToken(userId)
          : null;
      final key = _purchaseKey(purchase);
      if (userId == null || expectedToken == null) {
        _deferredPurchases[key] = purchase;
        return;
      }

      final txToken = _transactionAccountToken(purchase);
      if (txToken != null &&
          txToken.isNotEmpty &&
          txToken.toLowerCase() != expectedToken.toLowerCase()) {
        _log.warning('deferring IAP transaction bound to a different account');
        _deferredPurchases[key] = purchase;
        return;
      }

      if (!_verifyingKeys.add(key)) return;
      _deferredPurchases.remove(key);
      try {
        final result = await _verifyWithBackend(purchase);
        if (!ref.mounted) return;
        if (purchase.pendingCompletePurchase) {
          await _safeCompletePurchase(purchase);
        }
        final currentUserId = await _signedInUserId();
        if (!ref.mounted || currentUserId != userId) return;
        restore?.verifiedCount++;
        if (result.isSubscription) {
          final reconcileCtrl = ref.read(tierReconcileCtrlProvider.notifier);
          reconcileCtrl.markPurchasePending();
          final confirmed = await reconcileCtrl.reconcile(eager: true);
          if (!ref.mounted || (await _signedInUserId()) != userId) return;
          if (confirmed == null) {
            ref.invalidate(subscriptionStatusProvider);
          }
          ref.invalidate(creditsSummaryProvider);
        } else {
          ref.invalidate(creditsSummaryProvider);
          await ref.read(tierReconcileCtrlProvider.notifier).reconcile();
        }
        if (!ref.mounted || (await _signedInUserId()) != userId) return;
        if (restore == null) {
          state = state.copyWith(busy: false);
        }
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
      } finally {
        _verifyingKeys.remove(key);
      }
    } catch (e, st) {
      _log.warning('IAP backend verification failed', e, st);
      restore?.sawError = true;
      if (ref.mounted) {
        _emitFailureNotice(e);
      }
    } finally {
      if (ref.mounted && _activeRestore == null && _verifyingKeys.isEmpty) {
        state = state.copyWith(busy: false);
      }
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

  String _purchaseKey(PurchaseDetails purchase) =>
      '${purchase.productID}:${purchase.purchaseID ?? purchase.verificationData.serverVerificationData}';

  String? _transactionAccountToken(PurchaseDetails purchase) {
    if (purchase is SK2PurchaseDetails) {
      return purchase.appAccountToken?.trim();
    }
    if (purchase is GooglePlayPurchaseDetails) {
      return purchase.billingClientPurchase.obfuscatedAccountId?.trim();
    }
    return null;
  }

  String? _extractUserId(AuthState? auth) {
    if (auth is! AuthSignedIn) return null;
    final trimmed = auth.profile.id.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<String?> _signedInUserId() async {
    try {
      final auth =
          ref.read(authCtrlProvider).valueOrNull ??
          await ref.read(authCtrlProvider.future);
      return _extractUserId(auth);
    } catch (_) {
      return null;
    }
  }

  Future<String?> _resolveIapAccountToken(String userId) async {
    if (_cachedTokenUserId == userId && _cachedAccountToken != null) {
      return _cachedAccountToken;
    }
    final epoch = _tokenEpoch;
    final cancelFuture = _epochCancel.future;
    try {
      final status =
          await Future.any<SubscriptionStatus?>(<Future<SubscriptionStatus?>>[
            ref.read(subscriptionStatusProvider.future),
            cancelFuture.then((_) => null),
          ]);
      if (!ref.mounted || epoch != _tokenEpoch || status == null) return null;
      final currentUserId = await _signedInUserId();
      if (!ref.mounted || epoch != _tokenEpoch || currentUserId != userId) {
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

  void _cancelActiveRestore() {
    final session = _activeRestore;
    if (session == null) return;
    session.cancelled = true;
    if (!session.firstUpdate.isCompleted) {
      session.firstUpdate.complete();
    }
    _activeRestore = null;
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
