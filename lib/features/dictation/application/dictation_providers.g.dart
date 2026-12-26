// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'dictation_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(DictationSessionCtrl)
final dictationSessionCtrlProvider = DictationSessionCtrlFamily._();

final class DictationSessionCtrlProvider
    extends $NotifierProvider<DictationSessionCtrl, DictationSessionState> {
  DictationSessionCtrlProvider._({
    required DictationSessionCtrlFamily super.from,
    required EchoRegionKey super.argument,
  }) : super(
         retry: null,
         name: r'dictationSessionCtrlProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$dictationSessionCtrlHash();

  @override
  String toString() {
    return r'dictationSessionCtrlProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  DictationSessionCtrl create() => DictationSessionCtrl();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DictationSessionState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DictationSessionState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DictationSessionCtrlProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$dictationSessionCtrlHash() =>
    r'cef232b4d099ad307fb1ae941581b0e8d9c0bca7';

final class DictationSessionCtrlFamily extends $Family
    with
        $ClassFamilyOverride<
          DictationSessionCtrl,
          DictationSessionState,
          DictationSessionState,
          DictationSessionState,
          EchoRegionKey
        > {
  DictationSessionCtrlFamily._()
    : super(
        retry: null,
        name: r'dictationSessionCtrlProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  DictationSessionCtrlProvider call(EchoRegionKey region) =>
      DictationSessionCtrlProvider._(argument: region, from: this);

  @override
  String toString() => r'dictationSessionCtrlProvider';
}

abstract class _$DictationSessionCtrl extends $Notifier<DictationSessionState> {
  late final _$args = ref.$arg as EchoRegionKey;
  EchoRegionKey get region => _$args;

  DictationSessionState build(EchoRegionKey region);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<DictationSessionState, DictationSessionState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<DictationSessionState, DictationSessionState>,
              DictationSessionState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
