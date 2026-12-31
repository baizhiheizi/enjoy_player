/// User profile returned by `GET/PATCH /api/v1/profile` (camelCase JSON).
library;

import 'package:enjoy_player/core/json/json_cast.dart';
import 'package:enjoy_player/core/utils/avatar_url.dart';
import 'package:enjoy_player/domain/subscription_tier.dart';

export 'package:enjoy_player/domain/subscription_tier.dart'
    show SubscriptionTier, subscriptionTierFromJson;

const Object _unset = Object();

class UserProfile {
  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id']?.toString() ?? '',
      email: json['email'] as String? ?? '',
      name: json['name'] as String? ?? '',
      avatarUrl: rasterAvatarUrl(json['avatarUrl'] as String?),
      balance: _doubleFromJson(json['balance']),
      hasMixin: json['hasMixin'] as bool?,
      mixinId: json['mixinId']?.toString(),
      subscriptionTier: subscriptionTierFromJson(json['subscriptionTier']),
      subscriptionExpireDate: json['subscriptionExpireDate'] as String?,
      locale: json['locale'] as String?,
      learningLanguage: json['learningLanguage'] as String?,
      nativeLanguage: json['nativeLanguage'] as String?,
      goal: intFromJson(json['goal']),
      createdAt: json['createdAt'] as String?,
    );
  }
  const UserProfile({
    required this.id,
    required this.email,
    required this.name,
    this.avatarUrl,
    this.balance,
    this.hasMixin,
    this.mixinId,
    this.subscriptionTier,
    this.subscriptionExpireDate,
    this.locale,
    this.learningLanguage,
    this.nativeLanguage,
    this.goal,
    this.createdAt,
  });

  final String id;
  final String email;
  final String name;
  final String? avatarUrl;
  final double? balance;
  final bool? hasMixin;

  /// Linked Mixin number when present; null / empty means not linked.
  final String? mixinId;
  final SubscriptionTier? subscriptionTier;
  final String? subscriptionExpireDate;
  final String? locale;
  final String? learningLanguage;
  final String? nativeLanguage;
  final int? goal;
  final String? createdAt;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'email': email,
      'name': name,
      if (avatarUrl != null) 'avatarUrl': avatarUrl,
      if (balance != null) 'balance': balance,
      if (hasMixin != null) 'hasMixin': hasMixin,
      if (mixinId != null) 'mixinId': mixinId,
      if (subscriptionTier != null) 'subscriptionTier': subscriptionTier!.name,
      if (subscriptionExpireDate != null)
        'subscriptionExpireDate': subscriptionExpireDate,
      if (locale != null) 'locale': locale,
      if (learningLanguage != null) 'learningLanguage': learningLanguage,
      if (nativeLanguage != null) 'nativeLanguage': nativeLanguage,
      if (goal != null) 'goal': goal,
      if (createdAt != null) 'createdAt': createdAt,
    };
  }

  UserProfile copyWith({
    String? id,
    String? email,
    String? name,
    Object? avatarUrl = _unset,
    Object? balance = _unset,
    Object? hasMixin = _unset,
    Object? mixinId = _unset,
    Object? subscriptionTier = _unset,
    Object? subscriptionExpireDate = _unset,
    Object? locale = _unset,
    Object? learningLanguage = _unset,
    Object? nativeLanguage = _unset,
    Object? goal = _unset,
    Object? createdAt = _unset,
  }) {
    return UserProfile(
      id: id ?? this.id,
      email: email ?? this.email,
      name: name ?? this.name,
      avatarUrl: identical(avatarUrl, _unset)
          ? this.avatarUrl
          : avatarUrl as String?,
      balance: identical(balance, _unset)
          ? this.balance
          : (balance as num?)?.toDouble(),
      hasMixin: identical(hasMixin, _unset) ? this.hasMixin : hasMixin as bool?,
      mixinId: identical(mixinId, _unset) ? this.mixinId : mixinId as String?,
      subscriptionTier: identical(subscriptionTier, _unset)
          ? this.subscriptionTier
          : subscriptionTier as SubscriptionTier?,
      subscriptionExpireDate: identical(subscriptionExpireDate, _unset)
          ? this.subscriptionExpireDate
          : subscriptionExpireDate as String?,
      locale: identical(locale, _unset) ? this.locale : locale as String?,
      learningLanguage: identical(learningLanguage, _unset)
          ? this.learningLanguage
          : learningLanguage as String?,
      nativeLanguage: identical(nativeLanguage, _unset)
          ? this.nativeLanguage
          : nativeLanguage as String?,
      goal: identical(goal, _unset) ? this.goal : goal as int?,
      createdAt: identical(createdAt, _unset)
          ? this.createdAt
          : createdAt as String?,
    );
  }
}

double? _doubleFromJson(Object? value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString());
}
