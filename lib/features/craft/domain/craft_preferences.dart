/// Remembered Craft options (voices, IPA display).
library;

import 'package:enjoy_player/core/utils/list_equality.dart';
import 'package:meta/meta.dart';

/// User's last-used Craft choices, persisted across sessions.
///
/// The language pair is deliberately absent — it always re-seeds from the
/// learner's profile settings on entry (`AppPreferencesCtrl`).
@immutable
class CraftPreferences {
  const CraftPreferences({
    this.voices = const {},
    this.showIpa = true,
    this.reviewBeforeCraft = false,
  });

  static const CraftPreferences defaults = CraftPreferences();

  /// Base language code (e.g. `'en'`) → voice id the user picked.
  final Map<String, String> voices;

  /// Whether Craft cards display per-word IPA phonetics.
  final bool showIpa;

  /// Whether short inputs open Draft Review before translating and synthesizing.
  final bool reviewBeforeCraft;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CraftPreferences &&
        other.showIpa == showIpa &&
        other.reviewBeforeCraft == reviewBeforeCraft &&
        mapEquals(other.voices, voices);
  }

  @override
  int get hashCode => Object.hash(
    showIpa,
    reviewBeforeCraft,
    Object.hashAllUnordered(voices.entries),
  );

  CraftPreferences copyWith({
    Map<String, String>? voices,
    bool? showIpa,
    bool? reviewBeforeCraft,
  }) {
    return CraftPreferences(
      voices: voices ?? this.voices,
      showIpa: showIpa ?? this.showIpa,
      reviewBeforeCraft: reviewBeforeCraft ?? this.reviewBeforeCraft,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'v': 1,
      if (voices.isNotEmpty) 'voices': voices,
      if (!showIpa) 'showIpa': false,
      if (reviewBeforeCraft) 'reviewBeforeCraft': true,
    };
  }

  /// Total decode: unknown / ill-typed fields are ignored or fall back per
  /// field instead of throwing; a foreign schema version ignores the whole
  /// blob.
  static CraftPreferences fromJson(Map<String, dynamic> json) {
    if (json['v'] != 1) return defaults;

    final voices = _voicesFromJson(json['voices']);
    final showIpa = json['showIpa'] is bool
        ? json['showIpa'] as bool
        : defaults.showIpa;
    final reviewBeforeCraft = json['reviewBeforeCraft'] is bool
        ? json['reviewBeforeCraft'] as bool
        : defaults.reviewBeforeCraft;

    return CraftPreferences(
      voices: voices,
      showIpa: showIpa,
      reviewBeforeCraft: reviewBeforeCraft,
    );
  }

  /// Keeps non-empty string entries keyed by trimmed lowercase language code.
  static Map<String, String> _voicesFromJson(Object? raw) {
    if (raw is! Map) return const {};
    final out = <String, String>{};
    raw.forEach((key, value) {
      if (key is! String || value is! String) return;
      final base = key.trim().toLowerCase();
      final voiceId = value.trim();
      if (base.isEmpty || voiceId.isEmpty) return;
      out[base] = voiceId;
    });
    return out;
  }
}
