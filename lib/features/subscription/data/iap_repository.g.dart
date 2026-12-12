// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'iap_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(iapRepository)
final iapRepositoryProvider = IapRepositoryProvider._();

final class IapRepositoryProvider
    extends $FunctionalProvider<IapRepository, IapRepository, IapRepository>
    with $Provider<IapRepository> {
  IapRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'iapRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$iapRepositoryHash();

  @$internal
  @override
  $ProviderElement<IapRepository> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  IapRepository create(Ref ref) {
    return iapRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(IapRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<IapRepository>(value),
    );
  }
}

String _$iapRepositoryHash() => r'a4957087c81c649b0db9b8c497e753c77eb11318';
