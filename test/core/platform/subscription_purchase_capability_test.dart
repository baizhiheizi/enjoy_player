import 'package:enjoy_player/core/platform/subscription_purchase_capability.dart';
import 'package:enjoy_player/core/release/distribution_channel.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('resolvePurchaseChannel', () {
    test('windows and linux always resolve to externalCheckout', () {
      for (final channel in DistributionChannel.values) {
        expect(
          resolvePurchaseChannel(
            platform: TargetPlatform.windows,
            distributionChannel: channel,
          ),
          PurchaseChannel.externalCheckout,
        );
        expect(
          resolvePurchaseChannel(
            platform: TargetPlatform.linux,
            distributionChannel: channel,
          ),
          PurchaseChannel.externalCheckout,
        );
      }
    });

    test('macOS resolves by distribution channel', () {
      expect(
        resolvePurchaseChannel(
          platform: TargetPlatform.macOS,
          distributionChannel: DistributionChannel.direct,
        ),
        PurchaseChannel.externalCheckout,
      );
      expect(
        resolvePurchaseChannel(
          platform: TargetPlatform.macOS,
          distributionChannel: DistributionChannel.store,
        ),
        PurchaseChannel.storeIap,
      );
      expect(
        resolvePurchaseChannel(platform: TargetPlatform.macOS),
        PurchaseChannel.externalCheckout,
      );
    });

    test(
      'android resolves externalCheckout for direct and storeIap for store',
      () {
        expect(
          resolvePurchaseChannel(
            platform: TargetPlatform.android,
            distributionChannel: DistributionChannel.direct,
          ),
          PurchaseChannel.externalCheckout,
        );
        expect(
          resolvePurchaseChannel(
            platform: TargetPlatform.android,
            distributionChannel: DistributionChannel.store,
          ),
          PurchaseChannel.storeIap,
        );
        expect(
          resolvePurchaseChannel(platform: TargetPlatform.android),
          PurchaseChannel.storeIap,
        );
      },
    );

    test(
      'iOS always resolves to storeIap regardless of distribution channel',
      () {
        for (final channel in DistributionChannel.values) {
          expect(
            resolvePurchaseChannel(
              platform: TargetPlatform.iOS,
              distributionChannel: channel,
            ),
            PurchaseChannel.storeIap,
          );
        }
      },
    );
  });
}
