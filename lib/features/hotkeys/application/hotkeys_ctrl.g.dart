// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'hotkeys_ctrl.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(HotkeysCtrl)
final hotkeysCtrlProvider = HotkeysCtrlProvider._();

final class HotkeysCtrlProvider
    extends $AsyncNotifierProvider<HotkeysCtrl, Map<String, String>> {
  HotkeysCtrlProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hotkeysCtrlProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hotkeysCtrlHash();

  @$internal
  @override
  HotkeysCtrl create() => HotkeysCtrl();
}

String _$hotkeysCtrlHash() => r'd3efa1fce31e15661abece962e5c4f62ef3d0f7f';

abstract class _$HotkeysCtrl extends $AsyncNotifier<Map<String, String>> {
  FutureOr<Map<String, String>> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<AsyncValue<Map<String, String>>, Map<String, String>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<Map<String, String>>, Map<String, String>>,
              AsyncValue<Map<String, String>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
