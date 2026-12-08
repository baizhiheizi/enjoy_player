// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'asr_audio_extractor.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Singleton extractor (cheap; no state).

@ProviderFor(asrAudioExtractor)
final asrAudioExtractorProvider = AsrAudioExtractorProvider._();

/// Singleton extractor (cheap; no state).

final class AsrAudioExtractorProvider
    extends
        $FunctionalProvider<
          AsrAudioExtractor,
          AsrAudioExtractor,
          AsrAudioExtractor
        >
    with $Provider<AsrAudioExtractor> {
  /// Singleton extractor (cheap; no state).
  AsrAudioExtractorProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'asrAudioExtractorProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$asrAudioExtractorHash();

  @$internal
  @override
  $ProviderElement<AsrAudioExtractor> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AsrAudioExtractor create(Ref ref) {
    return asrAudioExtractor(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AsrAudioExtractor value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AsrAudioExtractor>(value),
    );
  }
}

String _$asrAudioExtractorHash() => r'6d9a5570cb6919372e9bd8329500ce0533ca02d8';
