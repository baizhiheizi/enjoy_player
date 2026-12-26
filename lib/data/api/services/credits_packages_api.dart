/// Rails `/api/v1/credits/packages` catalog and checkout.
library;

import 'package:enjoy_player/core/json/json_cast.dart';
import 'package:enjoy_player/data/api/checkout_client_tag.dart';
import 'package:enjoy_player/data/api/rest_api.dart';

class CreditsPackagesApi extends RestApi {
  CreditsPackagesApi(super.client);

  static const _path = '/api/v1/credits/packages';

  Future<JsonMap> listPackages() => client.getJson(_path);

  Future<JsonMap> startPackagePurchase({required String packageId}) =>
      client.postJson(
        '$_path/purchases',
        body: {'packageId': packageId, 'client': kNativeCheckoutClientTag},
      );
}
