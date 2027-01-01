/// Curated voice metadata from `/api/v1/ai/craft/voices`.
library;

import 'package:enjoy_player/core/json/json_cast.dart';

final class CraftVoiceSpec {
  const CraftVoiceSpec({
    required this.id,
    required this.label,
    required this.locale,
    required this.provider,
    required this.tier,
    required this.gender,
    required this.proRequired,
  });

  factory CraftVoiceSpec.fromJson(Map<String, dynamic> json) => CraftVoiceSpec(
    id: (json['id'] ?? '').toString(),
    label: (json['label'] ?? json['id'] ?? '').toString(),
    locale: (json['locale'] ?? '').toString(),
    provider: (json['provider'] ?? 'azure').toString(),
    tier: (json['tier'] ?? 'default').toString(),
    gender: (json['gender'] ?? 'female').toString(),
    proRequired: json['proRequired'] == true || json['pro_required'] == true,
  );

  final String id;
  final String label;
  final String locale;
  final String provider;
  final String tier;
  final String gender;
  final bool proRequired;

  bool get isPro => tier == 'pro' || proRequired;

  /// Concise `<shortName> · <region>` label for narrow chrome surfaces.
  String get compactLabel {
    final trimmed = label.trim();
    final parenStart = trimmed.indexOf('(');
    final shortName =
        (parenStart > 0 ? trimmed.substring(0, parenStart) : trimmed).trim();
    final region = _compactRegion(trimmed, parenStart, locale);
    if (region == null || region.isEmpty) return shortName;
    return '$shortName · $region';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CraftVoiceSpec &&
          other.id == id &&
          other.label == label &&
          other.locale == locale &&
          other.provider == provider &&
          other.tier == tier &&
          other.gender == gender &&
          other.proRequired == proRequired;

  @override
  int get hashCode =>
      Object.hash(id, label, locale, provider, tier, gender, proRequired);
}

final class CraftVoicesCapabilities {
  const CraftVoicesCapabilities({
    this.maxVoiceDurationSeconds = 180,
    this.asyncAsrThresholdSeconds = 180,
    this.maxSyncAudioBytes = 8 * 1024 * 1024,
    this.asrCreditsPerMinute = 640,
  });

  factory CraftVoicesCapabilities.fromJson(Map<String, dynamic>? json) {
    if (json == null) return defaults;
    return CraftVoicesCapabilities(
      maxVoiceDurationSeconds: _positiveInt(
        json['maxVoiceDurationSeconds'] ?? json['max_voice_duration_seconds'],
        defaults.maxVoiceDurationSeconds,
      ),
      asyncAsrThresholdSeconds: _positiveInt(
        json['asyncAsrThresholdSeconds'] ?? json['async_asr_threshold_seconds'],
        defaults.asyncAsrThresholdSeconds,
      ),
      maxSyncAudioBytes: _positiveInt(
        json['maxSyncAudioBytes'] ?? json['max_sync_audio_bytes'],
        defaults.maxSyncAudioBytes,
      ),
      asrCreditsPerMinute: _nonNegativeInt(
        json['asrCreditsPerMinute'] ?? json['asr_credits_per_minute'],
        defaults.asrCreditsPerMinute,
      ),
    );
  }

  static const CraftVoicesCapabilities defaults = CraftVoicesCapabilities();

  final int maxVoiceDurationSeconds;
  final int asyncAsrThresholdSeconds;
  final int maxSyncAudioBytes;
  final int asrCreditsPerMinute;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CraftVoicesCapabilities &&
          other.maxVoiceDurationSeconds == maxVoiceDurationSeconds &&
          other.asyncAsrThresholdSeconds == asyncAsrThresholdSeconds &&
          other.maxSyncAudioBytes == maxSyncAudioBytes &&
          other.asrCreditsPerMinute == asrCreditsPerMinute;

  @override
  int get hashCode => Object.hash(
    maxVoiceDurationSeconds,
    asyncAsrThresholdSeconds,
    maxSyncAudioBytes,
    asrCreditsPerMinute,
  );
}

final _kShortRegionCode = RegExp(r'^[A-Z]{2,3}$');
final _kLocaleRegionCode = RegExp(r'^[A-Za-z]{2,3}$');

String? _compactRegion(String trimmedLabel, int parenStart, String locale) {
  if (parenStart >= 0) {
    final parenEnd = trimmedLabel.indexOf(')', parenStart + 1);
    if (parenEnd > parenStart + 1) {
      final inner = trimmedLabel.substring(parenStart + 1, parenEnd);
      final token = inner.split(RegExp(r'[·•\-,|]')).first.trim();
      if (_kShortRegionCode.hasMatch(token)) return token;
    }
  }
  final parts = locale.trim().split(RegExp(r'[-_]'));
  if (parts.length >= 2 && _kLocaleRegionCode.hasMatch(parts[1])) {
    return parts[1].toUpperCase();
  }
  return null;
}

int _positiveInt(Object? raw, int fallback) {
  if (raw is num && raw.isFinite && raw > 0) return raw.toInt();
  return fallback;
}

int _nonNegativeInt(Object? raw, int fallback) {
  if (raw is num && raw.isFinite && raw >= 0) return raw.toInt();
  return fallback;
}

final class CraftVoicesCatalog {
  const CraftVoicesCatalog({
    required this.voices,
    required this.proUnlocked,
    this.defaultVoice,
    this.canonicalLocale,
    this.capabilities = CraftVoicesCapabilities.defaults,
  });

  factory CraftVoicesCatalog.fromJson(Map<String, dynamic> json) {
    final rawList = json['voices'];
    final voices = <CraftVoiceSpec>[];
    if (rawList is List) {
      for (final item in rawList) {
        final map = castJsonObjectOrNull(item);
        if (map != null) voices.add(CraftVoiceSpec.fromJson(map));
      }
    }
    return CraftVoicesCatalog(
      voices: voices,
      proUnlocked: json['proUnlocked'] == true || json['pro_unlocked'] == true,
      defaultVoice: (json['defaultVoice'] ?? json['default_voice'])?.toString(),
      canonicalLocale: (json['canonicalLocale'] ?? json['canonical_locale'])
          ?.toString(),
      capabilities: CraftVoicesCapabilities.fromJson(
        castJsonObjectOrNull(json['capabilities']),
      ),
    );
  }

  final List<CraftVoiceSpec> voices;
  final bool proUnlocked;
  final String? defaultVoice;
  final String? canonicalLocale;
  final CraftVoicesCapabilities capabilities;
}
