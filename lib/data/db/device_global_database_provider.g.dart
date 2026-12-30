// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'device_global_database_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Device-global Drift DB (`enjoy_player`) — API base URL, diagnostics, and
/// other settings that must be readable before sign-in (ADR-0012, ADR-0031).

@ProviderFor(deviceGlobalAppDatabase)
final deviceGlobalAppDatabaseProvider = DeviceGlobalAppDatabaseProvider._();

/// Device-global Drift DB (`enjoy_player`) — API base URL, diagnostics, and
/// other settings that must be readable before sign-in (ADR-0012, ADR-0031).

final class DeviceGlobalAppDatabaseProvider
    extends $FunctionalProvider<AppDatabase, AppDatabase, AppDatabase>
    with $Provider<AppDatabase> {
  /// Device-global Drift DB (`enjoy_player`) — API base URL, diagnostics, and
  /// other settings that must be readable before sign-in (ADR-0012, ADR-0031).
  DeviceGlobalAppDatabaseProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'deviceGlobalAppDatabaseProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$deviceGlobalAppDatabaseHash();

  @$internal
  @override
  $ProviderElement<AppDatabase> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AppDatabase create(Ref ref) {
    return deviceGlobalAppDatabase(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AppDatabase value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AppDatabase>(value),
    );
  }
}

String _$deviceGlobalAppDatabaseHash() =>
    r'86a373429642aeb371e25fd31d82629a0bef6491';
