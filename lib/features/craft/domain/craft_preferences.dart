/// Remembered Craft options (voices, IPA display).
library;

import 'package:flutter/foundation.dart';

import 'azure_voice.dart';

/// User's last-used Craft choices, persisted across sessions.
///
/// The language pair is deliberately absent — it always re-seeds from the
/// learner's profile settings on entry (`AppPreferencesCtrl`).
@immutable
class CraftPreferences {
  const CraftPreferences({this.voices = const {}, this.showIpa = true});

  static const CraftPreferences defaults = CraftPreferences();

  /// Base language code (e.g. `'en'`) → Azure voice id the user picked.
  final Map<String, String> voices;

  /// Whether Craft cards display per-word IPA phonetics.
  final bool showIpa;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CraftPreferences &&
        other.showIpa == showIpa &&
        mapEquals(other.voices, voices);
  }

  @override
  int get hashCode =>
      Object.hash(showIpa, Object.hashAllUnordered(voices.entries));

  CraftPreferences copyWith({Map<String, String>? voices, bool? showIpa}) {
    return CraftPreferences(
      voices: voices ?? this.voices,
      showIpa: showIpa ?? this.showIpa,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'v': 1,
      if (voices.isNotEmpty) 'voices': voices,
      if (!showIpa) 'showIpa': false,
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

    return CraftPreferences(voices: voices, showIpa: showIpa);
  }

  /// Keeps only entries whose id exists in the catalog and whose voice's
  /// base language matches the (lowercased) key.
  static Map<String, String> _voicesFromJson(Object? raw) {
    if (raw is! Map) return const {};
    final out = <String, String>{};
    raw.forEach((key, value) {
      if (key is! String || value is! String) return;
      final base = key.toLowerCase();
      final voice = kAzureVoices.where((v) => v.id == value).firstOrNull;
      if (voice == null || voice.baseLang != base) return;
      out[base] = value;
    });
    return out;
  }
}
