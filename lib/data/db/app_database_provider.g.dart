// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Per-user library + prefs (`enjoy_player_<userId>`). Requires sign-in
/// (ADR-0031 login-only access); use [deviceGlobalAppDatabaseProvider] for
/// device-global settings.

@ProviderFor(appDatabase)
final appDatabaseProvider = AppDatabaseProvider._();

/// Per-user library + prefs (`enjoy_player_<userId>`). Requires sign-in
/// (ADR-0031 login-only access); use [deviceGlobalAppDatabaseProvider] for
/// device-global settings.

final class AppDatabaseProvider
    extends $FunctionalProvider<AppDatabase, AppDatabase, AppDatabase>
    with $Provider<AppDatabase> {
  /// Per-user library + prefs (`enjoy_player_<userId>`). Requires sign-in
  /// (ADR-0031 login-only access); use [deviceGlobalAppDatabaseProvider] for
  /// device-global settings.
  AppDatabaseProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appDatabaseProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appDatabaseHash();

  @$internal
  @override
  $ProviderElement<AppDatabase> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AppDatabase create(Ref ref) {
    return appDatabase(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AppDatabase value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AppDatabase>(value),
    );
  }
}

String _$appDatabaseHash() => r'a3c10accdf30ff875f069b4a23ba0d1f7500dbe8';
