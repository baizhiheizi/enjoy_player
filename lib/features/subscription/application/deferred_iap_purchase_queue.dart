/// Deferred store purchases and in-flight verification keys: purchases that
/// arrive signed-out, tokenless, or bound to another account are retained
/// here and replayed one pass at a time once an owner signs in.
library;

import 'package:in_app_purchase/in_app_purchase.dart';

final class DeferredIapPurchaseQueue {
  final Set<String> _verifyingKeys = <String>{};
  final Map<String, PurchaseDetails> _deferredPurchases =
      <String, PurchaseDetails>{};
  bool _replayingDeferred = false;
  bool _replayRequested = false;

  bool get isNotEmpty => _deferredPurchases.isNotEmpty;

  bool get isEmpty => _deferredPurchases.isEmpty;

  bool get isVerifyingEmpty => _verifyingKeys.isEmpty;

  List<PurchaseDetails> get values =>
      _deferredPurchases.values.toList(growable: false);

  void defer(String key, PurchaseDetails purchase) {
    _deferredPurchases[key] = purchase;
  }

  void remove(String key) {
    _deferredPurchases.remove(key);
  }

  bool tryBeginVerifying(String key) => _verifyingKeys.add(key);

  void endVerifying(String key) {
    _verifyingKeys.remove(key);
  }

  Future<void> replay({
    required Future<void> Function(List<PurchaseDetails> purchases) handler,
    required bool Function() isMounted,
    required Future<String?> Function() signedInUserId,
  }) async {
    if (_replayingDeferred) {
      _replayRequested = true;
      return;
    }
    _replayingDeferred = true;
    try {
      do {
        _replayRequested = false;
        final userId = await signedInUserId();
        if (!isMounted() || userId == null || _deferredPurchases.isEmpty) {
          break;
        }
        final pending = _deferredPurchases.values.toList(growable: false);
        await handler(pending);
      } while (_replayRequested &&
          isMounted() &&
          _deferredPurchases.isNotEmpty);
    } finally {
      _replayingDeferred = false;
    }
  }
}
