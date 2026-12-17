// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'echo_practice_session.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(EchoPracticeSession)
final echoPracticeSessionProvider = EchoPracticeSessionProvider._();

final class EchoPracticeSessionProvider
    extends $NotifierProvider<EchoPracticeSession, EchoPracticeSessionState> {
  EchoPracticeSessionProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'echoPracticeSessionProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$echoPracticeSessionHash();

  @$internal
  @override
  EchoPracticeSession create() => EchoPracticeSession();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(EchoPracticeSessionState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<EchoPracticeSessionState>(value),
    );
  }
}

String _$echoPracticeSessionHash() =>
    r'3e53dee0a2ccdbd1d17248053b76a13890002e38';

abstract class _$EchoPracticeSession
    extends $Notifier<EchoPracticeSessionState> {
  EchoPracticeSessionState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<EchoPracticeSessionState, EchoPracticeSessionState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<EchoPracticeSessionState, EchoPracticeSessionState>,
              EchoPracticeSessionState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
