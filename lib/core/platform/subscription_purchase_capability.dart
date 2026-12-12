/// Purchase channel rules combining [TargetPlatform] and [DistributionChannel].
library;

import 'package:flutter/foundation.dart';

import 'package:enjoy_player/core/release/distribution_channel.dart';

enum PurchaseChannel { externalCheckout, storeIap }

/// Resolves the purchase channel from [platform] and [distributionChannel]
/// (`externalCheckout` for Windows, Linux, macOS-direct, and Android-direct;
/// `storeIap` for iOS, Android-store, and macOS-store).
PurchaseChannel resolvePurchaseChannel({
  TargetPlatform? platform,
  DistributionChannel? distributionChannel,
}) {
  final p = platform ?? defaultTargetPlatform;
  final channel =
      distributionChannel ?? resolveDistributionChannel(platform: p);
  return switch (p) {
    TargetPlatform.windows ||
    TargetPlatform.linux => PurchaseChannel.externalCheckout,
    TargetPlatform.macOS || TargetPlatform.android =>
      channel == DistributionChannel.direct
          ? PurchaseChannel.externalCheckout
          : PurchaseChannel.storeIap,
    TargetPlatform.iOS || TargetPlatform.fuchsia => PurchaseChannel.storeIap,
  };
}

/// Whether external browser checkout is enabled for [platform] and
/// [distributionChannel].
bool supportsExternalSubscriptionPurchase({
  TargetPlatform? platform,
  DistributionChannel? distributionChannel,
}) =>
    resolvePurchaseChannel(
      platform: platform,
      distributionChannel: distributionChannel,
    ) ==
    PurchaseChannel.externalCheckout;

/// Whether store IAP deferral applies for [platform] and
/// [distributionChannel].
bool showsMobilePurchaseUnavailable({
  TargetPlatform? platform,
  DistributionChannel? distributionChannel,
}) =>
    resolvePurchaseChannel(
      platform: platform,
      distributionChannel: distributionChannel,
    ) ==
    PurchaseChannel.storeIap;
