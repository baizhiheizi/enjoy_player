// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'lookup_section_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(lookupSheetTranslation)
final lookupSheetTranslationProvider = LookupSheetTranslationFamily._();

final class LookupSheetTranslationProvider
    extends
        $FunctionalProvider<
          AsyncValue<TranslationResult>,
          TranslationResult,
          FutureOr<TranslationResult>
        >
    with
        $FutureModifier<TranslationResult>,
        $FutureProvider<TranslationResult> {
  LookupSheetTranslationProvider._({
    required LookupSheetTranslationFamily super.from,
    required (LookupTranslationParams, {bool forceRefresh}) super.argument,
  }) : super(
         retry: noProviderRetry,
         name: r'lookupSheetTranslationProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$lookupSheetTranslationHash();

  @override
  String toString() {
    return r'lookupSheetTranslationProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<TranslationResult> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<TranslationResult> create(Ref ref) {
    final argument =
        this.argument as (LookupTranslationParams, {bool forceRefresh});
    return lookupSheetTranslation(
      ref,
      argument.$1,
      forceRefresh: argument.forceRefresh,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is LookupSheetTranslationProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$lookupSheetTranslationHash() =>
    r'783c2c0c7c545d0eeb5a1b8654b479f0bd63e639';

final class LookupSheetTranslationFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<TranslationResult>,
          (LookupTranslationParams, {bool forceRefresh})
        > {
  LookupSheetTranslationFamily._()
    : super(
        retry: noProviderRetry,
        name: r'lookupSheetTranslationProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  LookupSheetTranslationProvider call(
    LookupTranslationParams params, {
    bool forceRefresh = false,
  }) => LookupSheetTranslationProvider._(
    argument: (params, forceRefresh: forceRefresh),
    from: this,
  );

  @override
  String toString() => r'lookupSheetTranslationProvider';
}

@ProviderFor(lookupSheetContextual)
final lookupSheetContextualProvider = LookupSheetContextualFamily._();

final class LookupSheetContextualProvider
    extends
        $FunctionalProvider<
          AsyncValue<ContextualTranslationResult>,
          ContextualTranslationResult,
          FutureOr<ContextualTranslationResult>
        >
    with
        $FutureModifier<ContextualTranslationResult>,
        $FutureProvider<ContextualTranslationResult> {
  LookupSheetContextualProvider._({
    required LookupSheetContextualFamily super.from,
    required (LookupContextualParams, {bool forceRefresh}) super.argument,
  }) : super(
         retry: noProviderRetry,
         name: r'lookupSheetContextualProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$lookupSheetContextualHash();

  @override
  String toString() {
    return r'lookupSheetContextualProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<ContextualTranslationResult> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<ContextualTranslationResult> create(Ref ref) {
    final argument =
        this.argument as (LookupContextualParams, {bool forceRefresh});
    return lookupSheetContextual(
      ref,
      argument.$1,
      forceRefresh: argument.forceRefresh,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is LookupSheetContextualProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$lookupSheetContextualHash() =>
    r'5a41caab428ea7a11e6d765902833b28d46e40fd';

final class LookupSheetContextualFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<ContextualTranslationResult>,
          (LookupContextualParams, {bool forceRefresh})
        > {
  LookupSheetContextualFamily._()
    : super(
        retry: noProviderRetry,
        name: r'lookupSheetContextualProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  LookupSheetContextualProvider call(
    LookupContextualParams params, {
    bool forceRefresh = false,
  }) => LookupSheetContextualProvider._(
    argument: (params, forceRefresh: forceRefresh),
    from: this,
  );

  @override
  String toString() => r'lookupSheetContextualProvider';
}

@ProviderFor(lookupSheetDictionary)
final lookupSheetDictionaryProvider = LookupSheetDictionaryFamily._();

final class LookupSheetDictionaryProvider
    extends
        $FunctionalProvider<
          AsyncValue<DictionaryResult>,
          DictionaryResult,
          FutureOr<DictionaryResult>
        >
    with $FutureModifier<DictionaryResult>, $FutureProvider<DictionaryResult> {
  LookupSheetDictionaryProvider._({
    required LookupSheetDictionaryFamily super.from,
    required (LookupDictionaryParams, {bool forceRefresh}) super.argument,
  }) : super(
         retry: noProviderRetry,
         name: r'lookupSheetDictionaryProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$lookupSheetDictionaryHash();

  @override
  String toString() {
    return r'lookupSheetDictionaryProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<DictionaryResult> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<DictionaryResult> create(Ref ref) {
    final argument =
        this.argument as (LookupDictionaryParams, {bool forceRefresh});
    return lookupSheetDictionary(
      ref,
      argument.$1,
      forceRefresh: argument.forceRefresh,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is LookupSheetDictionaryProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$lookupSheetDictionaryHash() =>
    r'351ef1f64640421b6e9c75c978cecf2d78af79dc';

final class LookupSheetDictionaryFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<DictionaryResult>,
          (LookupDictionaryParams, {bool forceRefresh})
        > {
  LookupSheetDictionaryFamily._()
    : super(
        retry: noProviderRetry,
        name: r'lookupSheetDictionaryProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  LookupSheetDictionaryProvider call(
    LookupDictionaryParams params, {
    bool forceRefresh = false,
  }) => LookupSheetDictionaryProvider._(
    argument: (params, forceRefresh: forceRefresh),
    from: this,
  );

  @override
  String toString() => r'lookupSheetDictionaryProvider';
}
