// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'transcript_playback_highlight_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Echo-aware active cue index driven strictly by the 400 ms display bucket.
///
/// Returns `-1` when there are no lines. Never subscribes to the 50 ms karaoke
/// position stream so non-active transcript rows stay idle on word ticks.

@ProviderFor(activeCueIndex)
final activeCueIndexProvider = ActiveCueIndexFamily._();

/// Echo-aware active cue index driven strictly by the 400 ms display bucket.
///
/// Returns `-1` when there are no lines. Never subscribes to the 50 ms karaoke
/// position stream so non-active transcript rows stay idle on word ticks.

final class ActiveCueIndexProvider extends $FunctionalProvider<int, int, int>
    with $Provider<int> {
  /// Echo-aware active cue index driven strictly by the 400 ms display bucket.
  ///
  /// Returns `-1` when there are no lines. Never subscribes to the 50 ms karaoke
  /// position stream so non-active transcript rows stay idle on word ticks.
  ActiveCueIndexProvider._({
    required ActiveCueIndexFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'activeCueIndexProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$activeCueIndexHash();

  @override
  String toString() {
    return r'activeCueIndexProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<int> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  int create(Ref ref) {
    final argument = this.argument as String;
    return activeCueIndex(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ActiveCueIndexProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$activeCueIndexHash() => r'290c287ec01ca6c10526f7369c35ac53db6bf031';

/// Echo-aware active cue index driven strictly by the 400 ms display bucket.
///
/// Returns `-1` when there are no lines. Never subscribes to the 50 ms karaoke
/// position stream so non-active transcript rows stay idle on word ticks.

final class ActiveCueIndexFamily extends $Family
    with $FunctionalFamilyOverride<int, String> {
  ActiveCueIndexFamily._()
    : super(
        retry: null,
        name: r'activeCueIndexProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Echo-aware active cue index driven strictly by the 400 ms display bucket.
  ///
  /// Returns `-1` when there are no lines. Never subscribes to the 50 ms karaoke
  /// position stream so non-active transcript rows stay idle on word ticks.

  ActiveCueIndexProvider call(String mediaId) =>
      ActiveCueIndexProvider._(argument: mediaId, from: this);

  @override
  String toString() => r'activeCueIndexProvider';
}

/// Karaoke current-word index for the active cue on [mediaId].
///
/// Watches the 50 ms karaoke stream only after the karaoke setting and
/// display readiness gates pass and a valid active cue exists.

@ProviderFor(activeKaraokeWord)
final activeKaraokeWordProvider = ActiveKaraokeWordFamily._();

/// Karaoke current-word index for the active cue on [mediaId].
///
/// Watches the 50 ms karaoke stream only after the karaoke setting and
/// display readiness gates pass and a valid active cue exists.

final class ActiveKaraokeWordProvider
    extends $FunctionalProvider<int?, int?, int?>
    with $Provider<int?> {
  /// Karaoke current-word index for the active cue on [mediaId].
  ///
  /// Watches the 50 ms karaoke stream only after the karaoke setting and
  /// display readiness gates pass and a valid active cue exists.
  ActiveKaraokeWordProvider._({
    required ActiveKaraokeWordFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'activeKaraokeWordProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$activeKaraokeWordHash();

  @override
  String toString() {
    return r'activeKaraokeWordProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<int?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  int? create(Ref ref) {
    final argument = this.argument as String;
    return activeKaraokeWord(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int?>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ActiveKaraokeWordProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$activeKaraokeWordHash() => r'9b2fb7c98f2ca83e733f317f8700ff49d7a213ef';

/// Karaoke current-word index for the active cue on [mediaId].
///
/// Watches the 50 ms karaoke stream only after the karaoke setting and
/// display readiness gates pass and a valid active cue exists.

final class ActiveKaraokeWordFamily extends $Family
    with $FunctionalFamilyOverride<int?, String> {
  ActiveKaraokeWordFamily._()
    : super(
        retry: null,
        name: r'activeKaraokeWordProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Karaoke current-word index for the active cue on [mediaId].
  ///
  /// Watches the 50 ms karaoke stream only after the karaoke setting and
  /// display readiness gates pass and a valid active cue exists.

  ActiveKaraokeWordProvider call(String mediaId) =>
      ActiveKaraokeWordProvider._(argument: mediaId, from: this);

  @override
  String toString() => r'activeKaraokeWordProvider';
}

/// Backwards-compatible facade combining [activeCueIndexProvider] and
/// [activeKaraokeWordProvider].

@ProviderFor(transcriptPlaybackHighlight)
final transcriptPlaybackHighlightProvider =
    TranscriptPlaybackHighlightFamily._();

/// Backwards-compatible facade combining [activeCueIndexProvider] and
/// [activeKaraokeWordProvider].

final class TranscriptPlaybackHighlightProvider
    extends
        $FunctionalProvider<
          TranscriptPlaybackHighlight,
          TranscriptPlaybackHighlight,
          TranscriptPlaybackHighlight
        >
    with $Provider<TranscriptPlaybackHighlight> {
  /// Backwards-compatible facade combining [activeCueIndexProvider] and
  /// [activeKaraokeWordProvider].
  TranscriptPlaybackHighlightProvider._({
    required TranscriptPlaybackHighlightFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'transcriptPlaybackHighlightProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$transcriptPlaybackHighlightHash();

  @override
  String toString() {
    return r'transcriptPlaybackHighlightProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<TranscriptPlaybackHighlight> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  TranscriptPlaybackHighlight create(Ref ref) {
    final argument = this.argument as String;
    return transcriptPlaybackHighlight(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TranscriptPlaybackHighlight value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TranscriptPlaybackHighlight>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is TranscriptPlaybackHighlightProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$transcriptPlaybackHighlightHash() =>
    r'6593358edaae1550199695ceb65dbcff24f29a13';

/// Backwards-compatible facade combining [activeCueIndexProvider] and
/// [activeKaraokeWordProvider].

final class TranscriptPlaybackHighlightFamily extends $Family
    with $FunctionalFamilyOverride<TranscriptPlaybackHighlight, String> {
  TranscriptPlaybackHighlightFamily._()
    : super(
        retry: null,
        name: r'transcriptPlaybackHighlightProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Backwards-compatible facade combining [activeCueIndexProvider] and
  /// [activeKaraokeWordProvider].

  TranscriptPlaybackHighlightProvider call(String mediaId) =>
      TranscriptPlaybackHighlightProvider._(argument: mediaId, from: this);

  @override
  String toString() => r'transcriptPlaybackHighlightProvider';
}
