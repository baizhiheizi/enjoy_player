// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'store_iap_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(storeIapClient)
final storeIapClientProvider = StoreIapClientProvider._();

final class StoreIapClientProvider
    extends $FunctionalProvider<StoreIapClient, StoreIapClient, StoreIapClient>
    with $Provider<StoreIapClient> {
  StoreIapClientProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'storeIapClientProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$storeIapClientHash();

  @$internal
  @override
  $ProviderElement<StoreIapClient> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  StoreIapClient create(Ref ref) {
    return storeIapClient(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(StoreIapClient value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<StoreIapClient>(value),
    );
  }
}

String _$storeIapClientHash() => r'811b16611544860a80b43707feb7bfa27368639c';

@ProviderFor(storeProducts)
final storeProductsProvider = StoreProductsProvider._();

final class StoreProductsProvider
    extends
        $FunctionalProvider<
          AsyncValue<Map<String, ProductDetails>>,
          Map<String, ProductDetails>,
          FutureOr<Map<String, ProductDetails>>
        >
    with
        $FutureModifier<Map<String, ProductDetails>>,
        $FutureProvider<Map<String, ProductDetails>> {
  StoreProductsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'storeProductsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$storeProductsHash();

  @$internal
  @override
  $FutureProviderElement<Map<String, ProductDetails>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<Map<String, ProductDetails>> create(Ref ref) {
    return storeProducts(ref);
  }
}

String _$storeProductsHash() => r'68f110feedeff95adf5e57fd97c10f94d61939e2';

@ProviderFor(StoreIapCtrl)
final storeIapCtrlProvider = StoreIapCtrlProvider._();

final class StoreIapCtrlProvider
    extends $NotifierProvider<StoreIapCtrl, StoreIapState> {
  StoreIapCtrlProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'storeIapCtrlProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$storeIapCtrlHash();

  @$internal
  @override
  StoreIapCtrl create() => StoreIapCtrl();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(StoreIapState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<StoreIapState>(value),
    );
  }
}

String _$storeIapCtrlHash() => r'86882ec1a04d0679bfc10509a5753c085d3a3497';

abstract class _$StoreIapCtrl extends $Notifier<StoreIapState> {
  StoreIapState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<StoreIapState, StoreIapState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<StoreIapState, StoreIapState>,
              StoreIapState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
