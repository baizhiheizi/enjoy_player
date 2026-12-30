// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'proxy_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(proxyCredentialStore)
final proxyCredentialStoreProvider = ProxyCredentialStoreProvider._();

final class ProxyCredentialStoreProvider
    extends
        $FunctionalProvider<
          ProxyCredentialStoreBase,
          ProxyCredentialStoreBase,
          ProxyCredentialStoreBase
        >
    with $Provider<ProxyCredentialStoreBase> {
  ProxyCredentialStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'proxyCredentialStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$proxyCredentialStoreHash();

  @$internal
  @override
  $ProviderElement<ProxyCredentialStoreBase> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  ProxyCredentialStoreBase create(Ref ref) {
    return proxyCredentialStore(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ProxyCredentialStoreBase value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ProxyCredentialStoreBase>(value),
    );
  }
}

String _$proxyCredentialStoreHash() =>
    r'141db9b00d1096a4d8beae94ec853829732a0de1';

@ProviderFor(systemProxyCoordinator)
final systemProxyCoordinatorProvider = SystemProxyCoordinatorProvider._();

final class SystemProxyCoordinatorProvider
    extends
        $FunctionalProvider<
          SystemProxyCoordinator,
          SystemProxyCoordinator,
          SystemProxyCoordinator
        >
    with $Provider<SystemProxyCoordinator> {
  SystemProxyCoordinatorProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'systemProxyCoordinatorProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$systemProxyCoordinatorHash();

  @$internal
  @override
  $ProviderElement<SystemProxyCoordinator> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  SystemProxyCoordinator create(Ref ref) {
    return systemProxyCoordinator(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SystemProxyCoordinator value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SystemProxyCoordinator>(value),
    );
  }
}

String _$systemProxyCoordinatorHash() =>
    r'474f8e75d9652a3074e6ba1cdc9ad79ebe20c1bd';

@ProviderFor(NetworkProxySettings)
final networkProxySettingsProvider = NetworkProxySettingsProvider._();

final class NetworkProxySettingsProvider
    extends $AsyncNotifierProvider<NetworkProxySettings, ProxyConfig> {
  NetworkProxySettingsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'networkProxySettingsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$networkProxySettingsHash();

  @$internal
  @override
  NetworkProxySettings create() => NetworkProxySettings();
}

String _$networkProxySettingsHash() =>
    r'614df6dc3bd0f075c20a96bd027e7e4ad284a696';

abstract class _$NetworkProxySettings extends $AsyncNotifier<ProxyConfig> {
  FutureOr<ProxyConfig> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<ProxyConfig>, ProxyConfig>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<ProxyConfig>, ProxyConfig>,
              AsyncValue<ProxyConfig>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
