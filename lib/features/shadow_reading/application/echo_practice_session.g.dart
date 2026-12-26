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
    r'83e699aec7f081cdadb65860dcdadacaa8470088';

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

@ProviderFor(scoredRegionTake)
final scoredRegionTakeProvider = ScoredRegionTakeFamily._();

final class ScoredRegionTakeProvider
    extends
        $FunctionalProvider<
          ({String assessmentJson, String id})?,
          ({String assessmentJson, String id})?,
          ({String assessmentJson, String id})?
        >
    with $Provider<({String assessmentJson, String id})?> {
  ScoredRegionTakeProvider._({
    required ScoredRegionTakeFamily super.from,
    required EchoRegionKey super.argument,
  }) : super(
         retry: null,
         name: r'scoredRegionTakeProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$scoredRegionTakeHash();

  @override
  String toString() {
    return r'scoredRegionTakeProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<({String assessmentJson, String id})?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  ({String assessmentJson, String id})? create(Ref ref) {
    final argument = this.argument as EchoRegionKey;
    return scoredRegionTake(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(({String assessmentJson, String id})? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride:
          $SyncValueProvider<({String assessmentJson, String id})?>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ScoredRegionTakeProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$scoredRegionTakeHash() => r'54ab5bd93fead28780ca56a62f1be05f82c6a95d';

final class ScoredRegionTakeFamily extends $Family
    with
        $FunctionalFamilyOverride<
          ({String assessmentJson, String id})?,
          EchoRegionKey
        > {
  ScoredRegionTakeFamily._()
    : super(
        retry: null,
        name: r'scoredRegionTakeProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  ScoredRegionTakeProvider call(EchoRegionKey region) =>
      ScoredRegionTakeProvider._(argument: region, from: this);

  @override
  String toString() => r'scoredRegionTakeProvider';
}
