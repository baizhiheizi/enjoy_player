/// Subscription tier vocabulary and wire JSON decoder.
library;

import 'package:enjoy_player/core/json/json_cast.dart';

enum SubscriptionTier { free, lite, pro }

/// Decode the `subscriptionTier` JSON value into a [SubscriptionTier].
///
/// Free by default when the value is unknown, missing, or null. Mirrors the
/// case-insensitive server contract used by both `GET /api/v1/profile` and
/// `GET /api/v1/subscriptions`.
SubscriptionTier? subscriptionTierFromJson(Object? value) {
  final s = stringOrNull(value);
  if (s == null) return null;
  if (s == 'pro') return SubscriptionTier.pro;
  if (s == 'lite') return SubscriptionTier.lite;
  return SubscriptionTier.free;
}
