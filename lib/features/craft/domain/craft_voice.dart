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
}

final class CraftVoicesCatalog {
  const CraftVoicesCatalog({
    required this.voices,
    required this.proUnlocked,
    this.defaultVoice,
    this.canonicalLocale,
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
    );
  }

  final List<CraftVoiceSpec> voices;
  final bool proUnlocked;
  final String? defaultVoice;
  final String? canonicalLocale;
}
