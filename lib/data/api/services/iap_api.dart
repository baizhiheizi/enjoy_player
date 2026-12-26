/// REST client for native store purchase verification endpoints.
library;

import 'package:enjoy_player/core/json/json_cast.dart';
import 'package:enjoy_player/data/api/rest_api.dart';

class IapApi extends RestApi {
  IapApi(super.client);

  static const _path = '/api/v1/iap';

  Future<JsonMap> verifyApple({
    String? signedTransaction,
    String? transactionId,
    String? productId,
  }) => client.postJson(
    '$_path/apple/verify',
    body: {
      if (signedTransaction != null && signedTransaction.isNotEmpty)
        'signedTransaction': signedTransaction,
      if (transactionId != null && transactionId.isNotEmpty)
        'transactionId': transactionId,
      if (productId != null && productId.isNotEmpty) 'productId': productId,
    },
  );

  Future<JsonMap> verifyGooglePlay({
    required String productId,
    required String purchaseToken,
    String? kind,
  }) => client.postJson(
    '$_path/google_play/verify',
    body: {
      'productId': productId,
      'purchaseToken': purchaseToken,
      if (kind != null && kind.isNotEmpty) 'kind': kind,
    },
  );
}
