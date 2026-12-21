// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(SyncCtrl)
final syncCtrlProvider = SyncCtrlProvider._();

final class SyncCtrlProvider extends $NotifierProvider<SyncCtrl, int> {
  SyncCtrlProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'syncCtrlProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$syncCtrlHash();

  @$internal
  @override
  SyncCtrl create() => SyncCtrl();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int>(value),
    );
  }
}

String _$syncCtrlHash() => r'50d193eadf7c824c87ef185ff60f5f26e9c260b4';

abstract class _$SyncCtrl extends $Notifier<int> {
  int build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<int, int>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<int, int>,
              int,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
