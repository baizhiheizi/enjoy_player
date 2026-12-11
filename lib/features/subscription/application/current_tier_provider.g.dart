// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'current_tier_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The current subscription tier, as a single synchronous source of truth.
///
/// Prefers the live [subscriptionStatusProvider] effective tier (authoritative
/// active status, falling back to [SubscriptionTier.free] when expired);
/// falls back to the cached [UserProfile.subscriptionTier] carried by
/// [authCtrlProvider] so UI can render instantly on cold start before the
/// status fetch resolves. When signed out, resolves to [SubscriptionTier.free].
///
/// All tier indicators (sidebar chip, profile hero card) must read this
/// provider rather than [UserProfile.subscriptionTier] directly — see ADR-0041.

@ProviderFor(currentTier)
final currentTierProvider = CurrentTierProvider._();

/// The current subscription tier, as a single synchronous source of truth.
///
/// Prefers the live [subscriptionStatusProvider] effective tier (authoritative
/// active status, falling back to [SubscriptionTier.free] when expired);
/// falls back to the cached [UserProfile.subscriptionTier] carried by
/// [authCtrlProvider] so UI can render instantly on cold start before the
/// status fetch resolves. When signed out, resolves to [SubscriptionTier.free].
///
/// All tier indicators (sidebar chip, profile hero card) must read this
/// provider rather than [UserProfile.subscriptionTier] directly — see ADR-0041.

final class CurrentTierProvider
    extends
        $FunctionalProvider<
          SubscriptionTier,
          SubscriptionTier,
          SubscriptionTier
        >
    with $Provider<SubscriptionTier> {
  /// The current subscription tier, as a single synchronous source of truth.
  ///
  /// Prefers the live [subscriptionStatusProvider] effective tier (authoritative
  /// active status, falling back to [SubscriptionTier.free] when expired);
  /// falls back to the cached [UserProfile.subscriptionTier] carried by
  /// [authCtrlProvider] so UI can render instantly on cold start before the
  /// status fetch resolves. When signed out, resolves to [SubscriptionTier.free].
  ///
  /// All tier indicators (sidebar chip, profile hero card) must read this
  /// provider rather than [UserProfile.subscriptionTier] directly — see ADR-0041.
  CurrentTierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'currentTierProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$currentTierHash();

  @$internal
  @override
  $ProviderElement<SubscriptionTier> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  SubscriptionTier create(Ref ref) {
    return currentTier(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SubscriptionTier value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SubscriptionTier>(value),
    );
  }
}

String _$currentTierHash() => r'6f8af0658702ccc8abec98810ef7856e8c5f175a';
