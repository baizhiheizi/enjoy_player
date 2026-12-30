// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'subscription_status_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(subscriptionStatus)
final subscriptionStatusProvider = SubscriptionStatusProvider._();

final class SubscriptionStatusProvider
    extends
        $FunctionalProvider<
          AsyncValue<SubscriptionStatus>,
          SubscriptionStatus,
          FutureOr<SubscriptionStatus>
        >
    with
        $FutureModifier<SubscriptionStatus>,
        $FutureProvider<SubscriptionStatus> {
  SubscriptionStatusProvider._()
    : super(
        from: null,
        argument: null,
        retry: noProviderRetry,
        name: r'subscriptionStatusProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$subscriptionStatusHash();

  @$internal
  @override
  $FutureProviderElement<SubscriptionStatus> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<SubscriptionStatus> create(Ref ref) {
    return subscriptionStatus(ref);
  }
}

String _$subscriptionStatusHash() =>
    r'4718952ca4a48971083d0d04f2a311d7925a5410';

/// Session-scoped view of [subscriptionStatusProvider] that strips prior-user
/// data during reloads and errors after an account switch while preserving
/// same-user refresh continuity.

@ProviderFor(SubscriptionStatusView)
final subscriptionStatusViewProvider = SubscriptionStatusViewProvider._();

/// Session-scoped view of [subscriptionStatusProvider] that strips prior-user
/// data during reloads and errors after an account switch while preserving
/// same-user refresh continuity.
final class SubscriptionStatusViewProvider
    extends
        $NotifierProvider<
          SubscriptionStatusView,
          AsyncValue<SubscriptionStatus>
        > {
  /// Session-scoped view of [subscriptionStatusProvider] that strips prior-user
  /// data during reloads and errors after an account switch while preserving
  /// same-user refresh continuity.
  SubscriptionStatusViewProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'subscriptionStatusViewProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$subscriptionStatusViewHash();

  @$internal
  @override
  SubscriptionStatusView create() => SubscriptionStatusView();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AsyncValue<SubscriptionStatus> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AsyncValue<SubscriptionStatus>>(
        value,
      ),
    );
  }
}

String _$subscriptionStatusViewHash() =>
    r'54dbc3783704ddae7b369e7f702c62b5dfe9016f';

/// Session-scoped view of [subscriptionStatusProvider] that strips prior-user
/// data during reloads and errors after an account switch while preserving
/// same-user refresh continuity.

abstract class _$SubscriptionStatusView
    extends $Notifier<AsyncValue<SubscriptionStatus>> {
  AsyncValue<SubscriptionStatus> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<
              AsyncValue<SubscriptionStatus>,
              AsyncValue<SubscriptionStatus>
            >;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<SubscriptionStatus>,
                AsyncValue<SubscriptionStatus>
              >,
              AsyncValue<SubscriptionStatus>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
