/// Value types and wire enums for Craft 2.0 entries.
library;

enum CraftInputKind { voice, text }

enum CraftInputMode { nativeOrMixed, l2Polish }

enum CraftVariant { natural, concise, formal }

extension CraftVariantWire on CraftVariant {
  String get wireName => switch (this) {
    CraftVariant.natural => 'natural',
    CraftVariant.concise => 'concise',
    CraftVariant.formal => 'formal',
  };

  static CraftVariant parse(String? raw) => switch (raw) {
    'concise' => CraftVariant.concise,
    'formal' => CraftVariant.formal,
    _ => CraftVariant.natural,
  };
}

final class CraftHighlight {
  const CraftHighlight({required this.phrase, required this.note});

  factory CraftHighlight.fromJson(Map<String, dynamic> json) => CraftHighlight(
    phrase: (json['phrase'] ?? '').toString(),
    note: (json['note'] ?? '').toString(),
  );

  final String phrase;
  final String note;

  Map<String, dynamic> toJson() => {'phrase': phrase, 'note': note};

  @override
  bool operator ==(Object other) =>
      other is CraftHighlight && other.phrase == phrase && other.note == note;

  @override
  int get hashCode => Object.hash(phrase, note);
}

final class CraftAudioVariantMeta {
  const CraftAudioVariantMeta({
    required this.audioUrl,
    this.r2Key,
    this.durationMs,
    this.provider,
    this.format = 'mp3',
  });

  factory CraftAudioVariantMeta.fromJson(Map<String, dynamic> json) {
    final audioUrl = (json['audioUrl'] ?? json['audio_url'] ?? '').toString();
    final r2Key = (json['r2Key'] ?? json['r2_key'])?.toString();
    final durationRaw = json['durationMs'] ?? json['duration_ms'];
    final durationMs = durationRaw is num ? durationRaw.toInt() : null;
    final provider = json['provider']?.toString();
    final format = (json['format'] ?? 'mp3').toString();
    return CraftAudioVariantMeta(
      audioUrl: audioUrl,
      r2Key: r2Key,
      durationMs: durationMs,
      provider: provider,
      format: format,
    );
  }

  final String audioUrl;
  final String? r2Key;
  final int? durationMs;
  final String? provider;
  final String format;

  Map<String, dynamic> toJson() => {
    'audio_url': audioUrl,
    if (r2Key != null) 'r2_key': r2Key,
    if (durationMs != null) 'duration_ms': durationMs,
    if (provider != null) 'provider': provider,
    'format': format,
  };

  @override
  bool operator ==(Object other) =>
      other is CraftAudioVariantMeta &&
      other.audioUrl == audioUrl &&
      other.r2Key == r2Key &&
      other.durationMs == durationMs &&
      other.provider == provider &&
      other.format == format;

  @override
  int get hashCode =>
      Object.hash(audioUrl, r2Key, durationMs, provider, format);
}
