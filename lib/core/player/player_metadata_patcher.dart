/// Container-scoped callback decoupling `transcript` and `player_open_side_effects`
/// from `player_metadata_notifier.dart` / `player_controller.dart`.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef PatchPlayerLanguageIfUnknown =
    void Function({required String mediaId, required String language});

typedef PatchPlayerIfCurrent =
    void Function({
      required String mediaId,
      int? openGeneration,
      String? title,
      String? thumbnailUrl,
      String? language,
    });

/// Allows `TranscriptFetchCtrl` and `player_open_side_effects.dart` to patch
/// the open playback session without importing `player_metadata_notifier.dart`.
final class PlayerMetadataPatcher {
  PatchPlayerLanguageIfUnknown? _onPatchLanguageIfUnknown;
  PatchPlayerIfCurrent? _onPatchIfCurrent;

  void register({
    required PatchPlayerLanguageIfUnknown patchLanguageIfUnknown,
    required PatchPlayerIfCurrent patchIfCurrent,
  }) {
    _onPatchLanguageIfUnknown = patchLanguageIfUnknown;
    _onPatchIfCurrent = patchIfCurrent;
  }

  void clear({
    required PatchPlayerLanguageIfUnknown patchLanguageIfUnknown,
    required PatchPlayerIfCurrent patchIfCurrent,
  }) {
    if (identical(_onPatchLanguageIfUnknown, patchLanguageIfUnknown)) {
      _onPatchLanguageIfUnknown = null;
    }
    if (identical(_onPatchIfCurrent, patchIfCurrent)) {
      _onPatchIfCurrent = null;
    }
  }

  void patchLanguageIfUnknown({
    required String mediaId,
    required String language,
  }) {
    _onPatchLanguageIfUnknown?.call(mediaId: mediaId, language: language);
  }

  void patchIfCurrent({
    required String mediaId,
    int? openGeneration,
    String? title,
    String? thumbnailUrl,
    String? language,
  }) {
    _onPatchIfCurrent?.call(
      mediaId: mediaId,
      openGeneration: openGeneration,
      title: title,
      thumbnailUrl: thumbnailUrl,
      language: language,
    );
  }
}

final playerMetadataPatcherProvider = Provider<PlayerMetadataPatcher>(
  (ref) => PlayerMetadataPatcher(),
);
