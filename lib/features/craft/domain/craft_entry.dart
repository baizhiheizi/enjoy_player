/// Domain model and JSON codecs for Craft 2.0 cloud-synced entries.
library;

import 'dart:convert';

import 'package:enjoy_player/core/cache/lru_store.dart';
import 'package:enjoy_player/core/json/json_cast.dart';
import 'package:enjoy_player/core/utils/list_equality.dart';
import 'package:enjoy_player/data/db/app_database.dart';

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

final class CraftEntryModel {
  const CraftEntryModel({
    required this.id,
    required this.inputKind,
    required this.inputMode,
    required this.sourceText,
    this.sourceLanguage,
    required this.targetLanguage,
    this.nativeLanguage,
    required this.naturalText,
    required this.conciseText,
    required this.formalText,
    this.activeVariant = CraftVariant.natural,
    this.highlights = const [],
    this.tip,
    this.voice,
    this.audioVariants = const {},
    this.alignmentJson,
    this.bestPronunciationScore,
    this.practiceCount = 0,
    this.lastAssessmentJson,
    this.lastAssessmentVariant,
    this.lastTakePath,
    this.contextRef = const {},
    this.deletedAt,
    required this.createdAt,
    required this.updatedAt,
    this.isStreaming = false,
  });

  factory CraftEntryModel.fromRow(CraftEntryRow row) {
    return CraftEntryModel(
      id: row.id,
      inputKind: row.inputKind == 'voice'
          ? CraftInputKind.voice
          : CraftInputKind.text,
      inputMode: row.inputMode == 'l2_polish'
          ? CraftInputMode.l2Polish
          : CraftInputMode.nativeOrMixed,
      sourceText: row.sourceText,
      sourceLanguage: row.sourceLanguage,
      targetLanguage: row.targetLanguage,
      nativeLanguage: row.nativeLanguage,
      naturalText: row.naturalText,
      conciseText: row.conciseText,
      formalText: row.formalText,
      activeVariant: CraftVariantWire.parse(row.activeVariant),
      highlights: decodeCraftHighlightsJson(row.highlightsJson),
      tip: row.tip,
      voice: row.voice,
      audioVariants: decodeCraftAudioVariantsJson(row.audioVariantsJson),
      alignmentJson: row.alignmentJson,
      bestPronunciationScore: row.bestPronunciationScore,
      practiceCount: row.practiceCount,
      lastAssessmentJson: row.lastAssessmentJson,
      lastAssessmentVariant: row.lastAssessmentVariant == null
          ? null
          : CraftVariantWire.parse(row.lastAssessmentVariant),
      lastTakePath: row.lastTakePath,
      contextRef: decodeCraftContextRefJson(row.contextRefJson),
      deletedAt: row.deletedAt,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }

  factory CraftEntryModel.fromWireJson(Map<String, dynamic> json) {
    final now = DateTime.now().toUtc();
    final createdAt =
        _parseDate(json['createdAt'] ?? json['created_at']) ?? now;
    final updatedAt =
        _parseDate(json['updatedAt'] ?? json['updated_at']) ?? createdAt;
    final deletedAt = _parseDate(json['deletedAt'] ?? json['deleted_at']);
    final scoreRaw =
        json['bestPronunciationScore'] ?? json['best_pronunciation_score'];
    final practiceRaw = json['practiceCount'] ?? json['practice_count'];

    return CraftEntryModel(
      id: (json['id'] ?? '').toString(),
      inputKind: (json['inputKind'] ?? json['input_kind']) == 'voice'
          ? CraftInputKind.voice
          : CraftInputKind.text,
      inputMode: (json['inputMode'] ?? json['input_mode']) == 'l2_polish'
          ? CraftInputMode.l2Polish
          : CraftInputMode.nativeOrMixed,
      sourceText: (json['sourceText'] ?? json['source_text'] ?? '').toString(),
      sourceLanguage: (json['sourceLanguage'] ?? json['source_language'])
          ?.toString(),
      targetLanguage:
          (json['targetLanguage'] ?? json['target_language'] ?? 'en-US')
              .toString(),
      nativeLanguage: (json['nativeLanguage'] ?? json['native_language'])
          ?.toString(),
      naturalText: (json['naturalText'] ?? json['natural_text'] ?? '')
          .toString(),
      conciseText: (json['conciseText'] ?? json['concise_text'] ?? '')
          .toString(),
      formalText: (json['formalText'] ?? json['formal_text'] ?? '').toString(),
      activeVariant: CraftVariantWire.parse(
        (json['activeVariant'] ?? json['active_variant'])?.toString(),
      ),
      highlights: decodeCraftHighlightsDynamic(json['highlights']),
      tip: json['tip']?.toString(),
      voice: json['voice']?.toString(),
      audioVariants: decodeCraftAudioVariantsDynamic(
        json['audioVariants'] ?? json['audio_variants'],
      ),
      bestPronunciationScore: scoreRaw is num ? scoreRaw.toDouble() : null,
      practiceCount: practiceRaw is num ? practiceRaw.toInt() : 0,
      contextRef: decodeCraftContextRefDynamic(
        json['contextRef'] ?? json['context_ref'],
      ),
      deletedAt: deletedAt,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  final String id;
  final CraftInputKind inputKind;
  final CraftInputMode inputMode;
  final String sourceText;
  final String? sourceLanguage;
  final String targetLanguage;
  final String? nativeLanguage;
  final String naturalText;
  final String conciseText;
  final String formalText;
  final CraftVariant activeVariant;
  final List<CraftHighlight> highlights;
  final String? tip;
  final String? voice;
  final Map<String, CraftAudioVariantMeta> audioVariants;
  final String? alignmentJson;
  final double? bestPronunciationScore;
  final int practiceCount;
  final String? lastAssessmentJson;
  final CraftVariant? lastAssessmentVariant;
  final String? lastTakePath;
  final Map<String, dynamic> contextRef;
  final DateTime? deletedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isStreaming;

  String textForVariant([CraftVariant? variant]) {
    final target = variant ?? activeVariant;
    final candidate = switch (target) {
      CraftVariant.concise => conciseText,
      CraftVariant.formal => formalText,
      CraftVariant.natural => naturalText,
    };
    return candidate.isNotEmpty ? candidate : naturalText;
  }

  String get activeText => textForVariant(activeVariant);

  static String audioVariantKey({
    required CraftVariant variant,
    required String voice,
    double speed = 1.0,
  }) {
    final speedTag = (speed - 0.85).abs() < 0.01 ? '85' : '100';
    return '${variant.wireName}:$voice:$speedTag';
  }

  CraftAudioVariantMeta? resolveAudioVariant({
    CraftVariant? variant,
    String? voiceOverride,
    double speed = 1.0,
  }) {
    final v = variant ?? activeVariant;
    final targetVoice = (voiceOverride ?? voice ?? '').trim();
    final speedTag = (speed - 0.85).abs() < 0.01 ? '85' : '100';
    if (targetVoice.isNotEmpty) {
      final exact = audioVariants['${v.wireName}:$targetVoice:$speedTag'];
      if (exact != null && exact.audioUrl.isNotEmpty) return exact;
      final normalizedTarget = _normalizeVoiceKeyToken(targetVoice);
      for (final entry in audioVariants.entries) {
        final parts = entry.key.split(':');
        if (parts.length == 3 &&
            parts[0] == v.wireName &&
            parts[2] == speedTag &&
            _normalizeVoiceKeyToken(parts[1]) == normalizedTarget &&
            entry.value.audioUrl.isNotEmpty) {
          return entry.value;
        }
      }
      return null;
    }
    for (final entry in audioVariants.entries) {
      final parts = entry.key.split(':');
      if (parts.length == 3 &&
          parts[0] == v.wireName &&
          parts[2] == speedTag &&
          entry.value.audioUrl.isNotEmpty) {
        return entry.value;
      }
    }
    return null;
  }

  CraftEntryRow toRow({
    String syncStatus = 'synced',
    DateTime? serverUpdatedAt,
  }) => CraftEntryRow(
    id: id,
    inputKind: inputKind == CraftInputKind.voice ? 'voice' : 'text',
    inputMode: inputMode == CraftInputMode.l2Polish
        ? 'l2_polish'
        : 'native_or_mixed',
    sourceText: sourceText,
    sourceLanguage: sourceLanguage,
    targetLanguage: targetLanguage,
    nativeLanguage: nativeLanguage,
    naturalText: naturalText,
    conciseText: conciseText,
    formalText: formalText,
    activeVariant: activeVariant.wireName,
    highlightsJson: jsonEncode([for (final h in highlights) h.toJson()]),
    tip: tip,
    voice: voice,
    audioVariantsJson: jsonEncode({
      for (final entry in audioVariants.entries)
        entry.key: entry.value.toJson(),
    }),
    alignmentJson: alignmentJson,
    bestPronunciationScore: bestPronunciationScore,
    practiceCount: practiceCount,
    lastAssessmentJson: lastAssessmentJson,
    lastAssessmentVariant: lastAssessmentVariant?.wireName,
    lastTakePath: lastTakePath,
    contextRefJson: jsonEncode(contextRef),
    deletedAt: deletedAt,
    syncStatus: syncStatus,
    serverUpdatedAt: serverUpdatedAt,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );

  CraftEntryModel copyWith({
    CraftInputKind? inputKind,
    CraftInputMode? inputMode,
    String? sourceText,
    String? sourceLanguage,
    String? targetLanguage,
    String? nativeLanguage,
    String? naturalText,
    String? conciseText,
    String? formalText,
    CraftVariant? activeVariant,
    List<CraftHighlight>? highlights,
    String? tip,
    String? voice,
    Map<String, CraftAudioVariantMeta>? audioVariants,
    String? alignmentJson,
    double? bestPronunciationScore,
    int? practiceCount,
    String? lastAssessmentJson,
    CraftVariant? lastAssessmentVariant,
    String? lastTakePath,
    bool clearLastAssessment = false,
    Map<String, dynamic>? contextRef,
    DateTime? deletedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isStreaming,
  }) => CraftEntryModel(
    id: id,
    inputKind: inputKind ?? this.inputKind,
    inputMode: inputMode ?? this.inputMode,
    sourceText: sourceText ?? this.sourceText,
    sourceLanguage: sourceLanguage ?? this.sourceLanguage,
    targetLanguage: targetLanguage ?? this.targetLanguage,
    nativeLanguage: nativeLanguage ?? this.nativeLanguage,
    naturalText: naturalText ?? this.naturalText,
    conciseText: conciseText ?? this.conciseText,
    formalText: formalText ?? this.formalText,
    activeVariant: activeVariant ?? this.activeVariant,
    highlights: highlights ?? this.highlights,
    tip: tip ?? this.tip,
    voice: voice ?? this.voice,
    audioVariants: audioVariants ?? this.audioVariants,
    alignmentJson: alignmentJson ?? this.alignmentJson,
    bestPronunciationScore:
        bestPronunciationScore ?? this.bestPronunciationScore,
    practiceCount: practiceCount ?? this.practiceCount,
    lastAssessmentJson:
        lastAssessmentJson ??
        (clearLastAssessment ? null : this.lastAssessmentJson),
    lastAssessmentVariant:
        lastAssessmentVariant ??
        (clearLastAssessment ? null : this.lastAssessmentVariant),
    lastTakePath:
        lastTakePath ?? (clearLastAssessment ? null : this.lastTakePath),
    contextRef: contextRef ?? this.contextRef,
    deletedAt: deletedAt ?? this.deletedAt,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    isStreaming: isStreaming ?? this.isStreaming,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CraftEntryModel &&
          other.id == id &&
          other.inputKind == inputKind &&
          other.inputMode == inputMode &&
          other.sourceText == sourceText &&
          other.sourceLanguage == sourceLanguage &&
          other.targetLanguage == targetLanguage &&
          other.nativeLanguage == nativeLanguage &&
          other.naturalText == naturalText &&
          other.conciseText == conciseText &&
          other.formalText == formalText &&
          other.activeVariant == activeVariant &&
          listEquals(other.highlights, highlights) &&
          other.tip == tip &&
          other.voice == voice &&
          _flatMapEquals(other.audioVariants, audioVariants) &&
          other.alignmentJson == alignmentJson &&
          other.bestPronunciationScore == bestPronunciationScore &&
          other.practiceCount == practiceCount &&
          other.lastAssessmentJson == lastAssessmentJson &&
          other.lastAssessmentVariant == lastAssessmentVariant &&
          other.lastTakePath == lastTakePath &&
          _deepJsonEquals(other.contextRef, contextRef) &&
          other.deletedAt == deletedAt &&
          other.createdAt == createdAt &&
          other.updatedAt == updatedAt &&
          other.isStreaming == isStreaming;

  @override
  int get hashCode => Object.hashAll([
    id,
    inputKind,
    inputMode,
    sourceText,
    sourceLanguage,
    targetLanguage,
    nativeLanguage,
    naturalText,
    conciseText,
    formalText,
    activeVariant,
    Object.hashAll(highlights),
    tip,
    voice,
    Object.hashAllUnordered([
      for (final entry in audioVariants.entries)
        Object.hash(entry.key, entry.value),
    ]),
    alignmentJson,
    bestPronunciationScore,
    practiceCount,
    lastAssessmentJson,
    lastAssessmentVariant,
    lastTakePath,
    _deepJsonHash(contextRef),
    deletedAt,
    createdAt,
    updatedAt,
    isStreaming,
  ]);
}

bool _flatMapEquals<K, V>(Map<K, V> a, Map<K, V> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (final entry in a.entries) {
    if (!b.containsKey(entry.key) || b[entry.key] != entry.value) {
      return false;
    }
  }
  return true;
}

bool _deepJsonEquals(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (!b.containsKey(entry.key) ||
          !_deepJsonEquals(entry.value, b[entry.key])) {
        return false;
      }
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_deepJsonEquals(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}

int _deepJsonHash(Object? value) {
  if (value is Map) {
    return Object.hashAllUnordered([
      for (final entry in value.entries)
        Object.hash(entry.key, _deepJsonHash(entry.value)),
    ]);
  }
  if (value is List) {
    return Object.hashAll([for (final item in value) _deepJsonHash(item)]);
  }
  return value.hashCode;
}

final _highlightsDecodeMemo = L1Store<String, List<CraftHighlight>>(
  capacity: 128,
);

final _audioVariantsDecodeMemo =
    L1Store<String, Map<String, CraftAudioVariantMeta>>(capacity: 128);

final _contextRefDecodeMemo = L1Store<String, Map<String, dynamic>>(
  capacity: 128,
);

List<CraftHighlight> decodeCraftHighlightsJson(String raw) {
  if (raw.isEmpty) return const [];
  final cached = _highlightsDecodeMemo.peek(raw);
  if (cached != null) return cached;
  final decoded = _decodeCraftHighlightsJsonUncached(raw);
  _highlightsDecodeMemo.put(raw, decoded);
  return decoded;
}

List<CraftHighlight> _decodeCraftHighlightsJsonUncached(String raw) {
  try {
    return decodeCraftHighlightsDynamic(jsonDecode(raw));
  } on FormatException {
    return const [];
  }
}

List<CraftHighlight> decodeCraftHighlightsDynamic(dynamic value) {
  if (value is! List) return const [];
  final out = <CraftHighlight>[];
  for (final item in value) {
    final map = castJsonObjectOrNull(item);
    if (map != null) {
      final h = CraftHighlight.fromJson(map);
      if (h.phrase.isNotEmpty) out.add(h);
    }
  }
  return out;
}

Map<String, CraftAudioVariantMeta> decodeCraftAudioVariantsJson(String raw) {
  if (raw.isEmpty) return const {};
  final cached = _audioVariantsDecodeMemo.peek(raw);
  if (cached != null) return cached;
  final decoded = _decodeCraftAudioVariantsJsonUncached(raw);
  _audioVariantsDecodeMemo.put(raw, decoded);
  return decoded;
}

Map<String, CraftAudioVariantMeta> _decodeCraftAudioVariantsJsonUncached(
  String raw,
) {
  try {
    return decodeCraftAudioVariantsDynamic(jsonDecode(raw));
  } on FormatException {
    return const {};
  }
}

Map<String, CraftAudioVariantMeta> decodeCraftAudioVariantsDynamic(
  dynamic value,
) {
  final map = castJsonObjectOrNull(value);
  if (map == null) return const {};
  final out = <String, CraftAudioVariantMeta>{};
  map.forEach((key, v) {
    final metaMap = castJsonObjectOrNull(v);
    if (metaMap != null) {
      out[key] = CraftAudioVariantMeta.fromJson(metaMap);
    }
  });
  return out;
}

Map<String, dynamic> decodeCraftContextRefJson(String raw) {
  if (raw.isEmpty) return const {};
  final cached = _contextRefDecodeMemo.peek(raw);
  if (cached != null) return cached;
  final decoded = _decodeCraftContextRefJsonUncached(raw);
  _contextRefDecodeMemo.put(raw, decoded);
  return decoded;
}

Map<String, dynamic> _decodeCraftContextRefJsonUncached(String raw) {
  try {
    return decodeCraftContextRefDynamic(jsonDecode(raw));
  } on FormatException {
    return const {};
  }
}

Map<String, dynamic> decodeCraftContextRefDynamic(dynamic value) =>
    castJsonObjectOrNull(value) ?? const {};

DateTime? _parseDate(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  return DateTime.tryParse(value.toString());
}

String _normalizeVoiceKeyToken(String input) =>
    input.replaceAll('_', '').toLowerCase();
