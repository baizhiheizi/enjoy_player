/// Orchestrates store IAP verification calls and maps HTTP failures.
library;

import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/data/api/api_exception.dart';
import 'package:enjoy_player/data/api/rest_repository.dart';
import 'package:enjoy_player/data/api/services/api_providers.dart';
import 'package:enjoy_player/data/api/services/iap_api.dart';
import 'package:enjoy_player/features/subscription/domain/iap_verify_result.dart';

part 'iap_repository.g.dart';

@Riverpod(keepAlive: true)
IapRepository iapRepository(Ref ref) {
  return IapRepository(ref.watch(iapApiProvider));
}

class IapRepository with RestRepository {
  IapRepository(this._api);

  final IapApi _api;

  Future<IapVerifyResult> verifyApple({
    String? signedTransaction,
    String? transactionId,
    String? productId,
  }) => apiCall(
    () async => IapVerifyResult.fromJson(
      await _api.verifyApple(
        signedTransaction: signedTransaction,
        transactionId: transactionId,
        productId: productId,
      ),
    ),
  );

  Future<IapVerifyResult> verifyGooglePlay({
    required String productId,
    required String purchaseToken,
    String? kind,
  }) => apiCall(
    () async => IapVerifyResult.fromJson(
      await _api.verifyGooglePlay(
        productId: productId,
        purchaseToken: purchaseToken,
        kind: kind,
      ),
    ),
  );

  @override
  AppFailure mapApiException(ApiException e) {
    if (e.statusCode == 402) {
      return CreditsFailure.fromApiException(e);
    }
    if (e.statusCode == 409) {
      return SubscriptionConflictFailure(extractConflictMessage(e));
    }
    return NetworkFailure(e.message, statusCode: e.statusCode);
  }
}
