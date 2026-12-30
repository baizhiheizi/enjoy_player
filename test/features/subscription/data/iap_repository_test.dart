import 'dart:convert';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/iap_api.dart';
import 'package:enjoy_player/features/subscription/domain/iap_verify_result.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_tier.dart';
import 'package:enjoy_player/features/subscription/data/iap_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('IapRepository', () {
    test(
      'verifyApple sends snake_case payload and parses subscription',
      () async {
        late Map<String, dynamic> sentBody;
        late String sentPath;
        final client = MockClient((request) async {
          sentPath = request.url.path;
          sentBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'kind': 'subscription',
              'product_id': 'enjoy_pro_yearly',
              'transaction_id': '200000012345',
              'subscription': {
                'subscription_active': true,
                'subscription_tier': 'pro',
                'subscription_expire_date': '2027-01-01T00:00:00Z',
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        });
        final repo = IapRepository(
          IapApi(
            ApiClient(
              httpClient: client,
              getBaseUrl: () async => 'https://enjoy.bot',
              getAccessToken: () async => 'tok',
            ),
          ),
        );

        final result = await repo.verifyApple(
          signedTransaction: 'jws.token.here',
          transactionId: '200000012345',
          productId: 'enjoy_pro_yearly',
        );

        expect(sentPath, '/api/v1/iap/apple/verify');
        expect(sentBody['signed_transaction'], 'jws.token.here');
        expect(sentBody['transaction_id'], '200000012345');
        expect(sentBody['product_id'], 'enjoy_pro_yearly');
        expect(result.isSubscription, isTrue);
        expect(result.transactionId, '200000012345');
        final sub = result as IapSubscriptionVerifyResult;
        expect(sub.subscription?.subscriptionTier, SubscriptionTier.pro);
        expect(sub.subscription?.isPro, isTrue);
      },
    );

    test('verifyGooglePlay parses consumable response with order_id', () async {
      late Map<String, dynamic> sentBody;
      late String sentPath;
      final client = MockClient((request) async {
        sentPath = request.url.path;
        sentBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'kind': 'consumable',
            'product_id': 'enjoy_credits_standard',
            'order_id': 'GPA.1234-5678',
            'package_id': 'credits_standard',
            'credits_granted': 1700000,
            'permanent_available': 1750000,
            'idempotent_replay': false,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final repo = IapRepository(
        IapApi(
          ApiClient(
            httpClient: client,
            getBaseUrl: () async => 'https://enjoy.bot',
            getAccessToken: () async => 'tok',
          ),
        ),
      );

      final result = await repo.verifyGooglePlay(
        productId: 'enjoy_credits_standard',
        purchaseToken: 'ptok_123',
        kind: 'consumable',
      );

      expect(sentPath, '/api/v1/iap/google_play/verify');
      expect(sentBody['product_id'], 'enjoy_credits_standard');
      expect(sentBody['purchase_token'], 'ptok_123');
      expect(sentBody['kind'], 'consumable');
      expect(result.isConsumable, isTrue);
      expect(result.transactionId, 'GPA.1234-5678');
      final consumable = result as IapConsumableVerifyResult;
      expect(consumable.packageId, 'credits_standard');
      expect(consumable.creditsGranted, 1700000);
      expect(consumable.permanentAvailable, 1750000);
      expect(result.idempotentReplay, isFalse);
    });

    test(
      'maps 409 conflict JSON message to SubscriptionConflictFailure',
      () async {
        final client = MockClient((_) async {
          return http.Response(
            jsonEncode({
              'error': 'billing_channel_conflict',
              'message': 'Active Stripe subscription exists.',
              'provider': 'stripe',
            }),
            409,
            headers: {'content-type': 'application/json'},
          );
        });
        final repo = IapRepository(
          IapApi(
            ApiClient(
              httpClient: client,
              getBaseUrl: () async => 'https://enjoy.bot',
              getAccessToken: () async => 'tok',
            ),
          ),
        );

        expect(
          () => repo.verifyApple(signedTransaction: 'jws'),
          throwsA(
            isA<SubscriptionConflictFailure>().having(
              (e) => e.message,
              'message',
              'Active Stripe subscription exists.',
            ),
          ),
        );
      },
    );

    test('maps 503 to NetworkFailure with statusCode 503', () async {
      final client = MockClient((_) async => http.Response('{}', 503));
      final repo = IapRepository(
        IapApi(
          ApiClient(
            httpClient: client,
            getBaseUrl: () async => 'https://enjoy.bot',
            getAccessToken: () async => 'tok',
          ),
        ),
      );

      expect(
        () => repo.verifyGooglePlay(
          productId: 'enjoy_pro_monthly',
          purchaseToken: 'tok',
        ),
        throwsA(
          isA<NetworkFailure>().having((e) => e.statusCode, 'statusCode', 503),
        ),
      );
    });
  });
}
