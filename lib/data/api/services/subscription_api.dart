/// REST client for Enjoy subscription endpoints.
library;

import 'package:enjoy_player/core/json/json_cast.dart';
import 'package:enjoy_player/data/api/checkout_client_tag.dart';
import 'package:enjoy_player/data/api/rest_api.dart';
import 'package:enjoy_player/features/subscription/domain/payment_processor.dart';

class SubscriptionApi extends RestApi {
  SubscriptionApi(super.client);

  static const _path = '/api/v1/subscriptions';

  Future<JsonMap> getStatus() => client.getJson(_path);

  Future<JsonMap> listPlans() => client.getJson('$_path/plans');

  Future<JsonMap> purchase({
    required int months,
    PaymentProcessor processor = PaymentProcessor.stripe,
    required String tier,
  }) => client.postJson(
    _path,
    body: {
      'months': months,
      'processor': processor.apiValue,
      'tier': tier,
      'client': kNativeCheckoutClientTag,
    },
  );

  Future<JsonMap> startAutoRenew({required String planId}) => client.postJson(
    '$_path/auto_renew',
    body: {'planId': planId, 'client': kNativeCheckoutClientTag},
  );

  Future<JsonMap> cancelAutoRenew() => client.postJson('$_path/cancel');

  Future<JsonMap> createPortalSession({String? returnUrl}) => client.postJson(
    '$_path/portal',
    body: {
      'client': kNativeCheckoutClientTag,
      if (returnUrl != null && returnUrl.isNotEmpty) 'returnUrl': returnUrl,
    },
  );
}
