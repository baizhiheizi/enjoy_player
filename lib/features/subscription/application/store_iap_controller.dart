/// StoreKit 2 and Google Play purchase orchestration and stream observer.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:logging/logging.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/features/subscription/application/membership_actions.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/subscription/application/store_iap_purchase_helpers.dart';
import 'package:enjoy_player/features/subscription/application/store_iap_state.dart';
import 'package:enjoy_player/features/subscription/application/store_purchase_pipeline.dart';
import 'package:enjoy_player/features/subscription/application/store_restore_coordinator.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/subscription/application/tier_reconcile_provider.dart';
import 'package:enjoy_player/features/subscription/data/iap_repository.dart';
import 'package:enjoy_player/features/subscription/data/store_iap_client.dart';
import 'package:enjoy_player/features/subscription/domain/iap_catalog.dart';
import 'package:enjoy_player/features/subscription/domain/iap_verify_result.dart';

export 'package:enjoy_player/features/subscription/application/store_iap_state.dart';

part 'store_iap_controller.g.dart';

final Logger _log = logNamed('subscription.iap');

final class StoreProductQueryException implements Exception {
  const StoreProductQueryException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() =>
      code == null ? message : 'StoreProductQueryException($code): $message';
}

@Riverpod(keepAlive: true)
StoreIapClient storeIapClient(Ref ref) => FlutterStoreIapClient();

@Riverpod(keepAlive: false)
Future<Map<String, ProductDetails>> storeProducts(Ref ref) async {
  if (!MembershipActions.current().storeIap) {
    return const <String, ProductDetails>{};
  }
  final client = ref.watch(storeIapClientProvider);
  final available = await client.isAvailable();
  if (!available) {
    return const <String, ProductDetails>{};
  }
  final response = await client.queryProductDetails(kIapAllProductIds);
  if (response.error != null) {
    throw StoreProductQueryException(
      response.error!.message,
      code: response.error!.code,
    );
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
  final StoreRestoreCoordinator _restoreCoordinator = StoreRestoreCoordinator();
  late final StorePurchasePipeline _pipeline = StorePurchasePipeline(
    session: ref.read(accountSessionCtrlProvider),
    isMounted: () => ref.mounted,
    readUserId: () async {
      final auth =
          ref.read(authCtrlProvider).value ??
          await ref.read(authCtrlProvider.future);
      return accountId(auth);
    },
    readStatusFuture: () => ref.read(subscriptionStatusProvider.future),
    readIapRepository: () => ref.read(iapRepositoryProvider),
    readStoreClient: () => ref.read(storeIapClientProvider),
  );
  int _noticeCounter = 0;
  Future<void>? _ensureStartedInFlight;

  @visibleForTesting
  Duration restoreSettleDuration = const Duration(milliseconds: 250);

  @override
  StoreIapState build() {
    ref.listen(accountSessionCtrlProvider, (_, next) {
      final nextUserId = next.userId;
      _pipeline.onAccountChanged(next);
      _restoreCoordinator.cancel();
      state = state.copyWith(busy: false, clearNotice: true);
      if (nextUserId != null && _pipeline.hasDeferred) {
        unawaited(_pipeline.replayDeferred(handlePurchaseUpdates));
      }
    });
    ref.onDispose(() {
      _restoreCoordinator.cancel();
      unawaited(_purchaseSub?.cancel());
      _purchaseSub = null;
    });
    return const StoreIapState();
  }

  StoreIapClient get _client => ref.read(storeIapClientProvider);

  Future<void> ensureStarted() async {
    if (!MembershipActions.current().storeIap) return;
    if (state.started && state.available) {
      if (_pipeline.hasDeferred) {
        unawaited(_pipeline.replayDeferred(handlePurchaseUpdates));
      }
      return;
    }
    final existing = _ensureStartedInFlight;
    if (existing != null) {
      await existing;
      return;
    }
    final future = _doEnsureStarted();
    _ensureStartedInFlight = future;
    try {
      await future;
    } finally {
      if (identical(_ensureStartedInFlight, future)) {
        _ensureStartedInFlight = null;
      }
    }
  }

  Future<void> _doEnsureStarted() async {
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
        if (ref.mounted) {
          _emitNotice(StoreIapNoticeKind.error, message: error.toString());
        }
      },
    );
    state = state.copyWith(started: true, available: true);
    _pipeline.warmAccountToken(
      userId: ref.read(accountSessionCtrlProvider).userId,
      statusAsync: ref.read(subscriptionStatusViewProvider),
    );
    if (_pipeline.hasDeferred) {
      unawaited(_pipeline.replayDeferred(handlePurchaseUpdates));
    }
  }

  Future<bool> _launchStorePurchase(
    String label,
    Future<bool> Function() launch,
  ) async {
    await ensureStarted();
    if (!ref.mounted) return false;
    state = state.copyWith(busy: true);
    try {
      final launched = await launch();
      if (!launched) {
        throw StateError('store_purchase_launch_failed');
      }
      return true;
    } catch (e, st) {
      _log.warning('$label failed', e, st);
      if (ref.mounted) {
        state = state.copyWith(busy: false);
      }
      rethrow;
    }
  }

  Future<bool> purchaseSubscription({required ProductDetails product}) async {
    if (!MembershipActions.current().storeIap) return false;
    final accountToken = await _pipeline.requireAccountToken();
    if (!ref.mounted) return false;
    final status = ref.read(subscriptionStatusViewProvider).value;
    if (status != null &&
        status.hasActiveAutoRenewPlan &&
        !status.isStoreManaged) {
      throw const SubscriptionConflictFailure('');
    }

    return _launchStorePurchase('purchaseSubscription', () async {
      final oldSubscription = defaultTargetPlatform == TargetPlatform.android
          ? await _client.findActiveGooglePlaySubscription(
              applicationUserName: accountToken,
            )
          : null;
      final replacementMode =
          oldSubscription != null && oldSubscription.productID != product.id
          ? replacementModeForSwitch(
              oldProductId: oldSubscription.productID,
              newProductId: product.id,
            )
          : null;
      final effectiveOld =
          oldSubscription != null && oldSubscription.productID != product.id
          ? oldSubscription
          : null;
      return _client.buySubscription(
        productDetails: product,
        applicationUserName: accountToken,
        oldSubscription: effectiveOld,
        replacementMode: replacementMode,
      );
    });
  }

  Future<bool> purchaseConsumable({required ProductDetails product}) async {
    if (!MembershipActions.current().storeIap) return false;
    final accountToken = await _pipeline.requireAccountToken();
    if (!ref.mounted) return false;
    return _launchStorePurchase(
      'purchaseConsumable',
      () => _client.buyConsumable(
        productDetails: product,
        applicationUserName: accountToken,
      ),
    );
  }

  Future<void> restorePurchases() async {
    if (!MembershipActions.current().storeIap) return;
    final accountToken = await _pipeline.requireAccountToken();
    if (!ref.mounted) return;
    await ensureStarted();
    if (!ref.mounted) return;
    state = state.copyWith(busy: true);
    final result = await _restoreCoordinator.run(
      launch: () => _client.restorePurchases(applicationUserName: accountToken),
      settleDuration: restoreSettleDuration,
    );
    if (ref.mounted && !result.cancelled) {
      state = state.copyWith(busy: false);
      if (!result.launchFailed &&
          result.verifiedCount == 0 &&
          !result.sawError) {
        _emitNotice(StoreIapNoticeKind.restoreEmpty);
      }
    }
    final error = result.error;
    if (error != null) {
      Error.throwWithStackTrace(error, result.stackTrace ?? StackTrace.current);
    }
  }

  @visibleForTesting
  Future<void> handlePurchaseUpdates(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      if (purchase.productID.isEmpty) continue;
      _restoreCoordinator.noteUpdate();
      try {
        switch (purchase.status) {
          case PurchaseStatus.pending:
          case PurchaseStatus.canceled:
            if (ref.mounted && _restoreCoordinator.session == null) {
              state = state.copyWith(busy: false);
            }
          case PurchaseStatus.error:
            _log.warning('store purchase error: ${purchase.error?.message}');
            _restoreCoordinator.recordError();
            if (ref.mounted) {
              if (_restoreCoordinator.session == null) {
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
            _restoreCoordinator.trackInFlight(verifyFuture);
            await verifyFuture;
        }
      } catch (e, st) {
        _log.warning('handlePurchaseUpdates failed', e, st);
        _restoreCoordinator.recordError();
        if (ref.mounted) {
          if (_restoreCoordinator.session == null) {
            state = state.copyWith(busy: false);
          }
          _emitFailureNotice(e);
        }
      }
    }
  }

  Future<void> _verifyAndComplete(PurchaseDetails purchase) async {
    final restore = _restoreCoordinator.session;
    try {
      final outcome = await _pipeline.verifyPurchase(purchase);
      if (outcome case StorePurchaseFailed(:final error, :final stackTrace)) {
        _log.warning('IAP backend verification failed', error, stackTrace);
        restore?.sawError = true;
        if (ref.mounted) {
          _emitFailureNotice(error);
        }
        return;
      }
      if (outcome case StorePurchaseVerified(:final result, :final userId)) {
        restore?.verifiedCount++;
        await ref
            .read(tierReconcileCtrlProvider.notifier)
            .reconcileAfterStorePurchase(isSubscription: result.isSubscription);
        if (!ref.mounted ||
            accountId(ref.read(authCtrlProvider).value) != userId) {
          return;
        }
        if (restore == null) {
          state = state.copyWith(busy: false);
        }
        if (purchase.status == PurchaseStatus.restored) {
          _emitNotice(StoreIapNoticeKind.restored);
        } else {
          switch (result) {
            case IapConsumableVerifyResult(:final creditsGranted):
              _emitNotice(
                StoreIapNoticeKind.creditsGranted,
                creditsGranted: creditsGranted,
              );
            case IapSubscriptionVerifyResult():
              _emitNotice(StoreIapNoticeKind.subscriptionActivated);
            case IapUnknownVerifyResult():
              _emitNotice(StoreIapNoticeKind.verificationPending);
          }
        }
      }
    } catch (e, st) {
      _log.warning('IAP backend verification failed', e, st);
      restore?.sawError = true;
      if (ref.mounted) {
        _emitFailureNotice(e);
      }
    } finally {
      if (ref.mounted &&
          _restoreCoordinator.session == null &&
          _pipeline.isVerifyingEmpty) {
        state = state.copyWith(busy: false);
      }
    }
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
