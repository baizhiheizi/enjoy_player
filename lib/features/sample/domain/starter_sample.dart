/// Domain models for the bundled starter sample manifest.
library;

import 'package:enjoy_player/data/subtitle/transcript_line.dart';

final class StarterSampleLine {
  const StarterSampleLine({
    required this.id,
    required this.order,
    required this.startMs,
    required this.durationMs,
    required this.text,
    required this.translations,
    required this.reusableChunk,
    required this.scenario,
    required this.scenarioTranslations,
    required this.tip,
    required this.tipTranslations,
  });

  factory StarterSampleLine.fromJson(Map<String, dynamic> json) {
    return StarterSampleLine(
      id: json['id'] as String,
      order: (json['order'] as num).toInt(),
      startMs: (json['startMs'] as num).toInt(),
      durationMs: (json['durationMs'] as num).toInt(),
      text: json['text'] as String,
      translations: _stringMap(json['translations']),
      reusableChunk: json['reusableChunk'] as String? ?? '',
      scenario: json['scenario'] as String? ?? '',
      scenarioTranslations: _stringMap(json['scenarioTranslations']),
      tip: json['tip'] as String? ?? '',
      tipTranslations: _stringMap(json['tipTranslations']),
    );
  }

  final String id;
  final int order;
  final int startMs;
  final int durationMs;
  final String text;
  final Map<String, String> translations;
  final String reusableChunk;
  final String scenario;
  final Map<String, String> scenarioTranslations;
  final String tip;
  final Map<String, String> tipTranslations;

  double get startSec => startMs / 1000.0;
  double get endSec => (startMs + durationMs) / 1000.0;

  String? translationForLocale(String localeTag) =>
      _lookupLocalized(translations, localeTag);

  String scenarioForLocale(String localeTag) =>
      _lookupLocalized(scenarioTranslations, localeTag) ?? scenario;

  String tipForLocale(String localeTag) =>
      _lookupLocalized(tipTranslations, localeTag) ?? tip;

  TranscriptLine toPrimaryTranscriptLine() =>
      TranscriptLine(text: text, startMs: startMs, durationMs: durationMs);

  TranscriptLine? toSecondaryTranscriptLine(String localeTag) {
    final translated = translationForLocale(localeTag);
    if (translated == null || translated.trim().isEmpty) return null;
    return TranscriptLine(
      text: translated,
      startMs: startMs,
      durationMs: durationMs,
    );
  }
}

final class StarterSampleManifest {
  const StarterSampleManifest({
    required this.schemaVersion,
    required this.id,
    required this.title,
    required this.titleZh,
    required this.description,
    required this.descriptionZh,
    required this.language,
    required this.translationLanguage,
    required this.license,
    required this.mediaKind,
    required this.audioAsset,
    required this.audioUrl,
    required this.durationMs,
    required this.placeholderAudio,
    required this.swapNote,
    required this.lines,
  });

  factory StarterSampleManifest.fromJson(Map<String, dynamic> json) {
    final rawLines = json['lines'] as List<dynamic>? ?? const [];
    return StarterSampleManifest(
      schemaVersion: (json['schemaVersion'] as num).toInt(),
      id: json['id'] as String,
      title: json['title'] as String,
      titleZh: json['titleZh'] as String? ?? json['title'] as String,
      description: json['description'] as String? ?? '',
      descriptionZh:
          json['descriptionZh'] as String? ??
          json['description'] as String? ??
          '',
      language: json['language'] as String? ?? 'en-US',
      translationLanguage: json['translationLanguage'] as String? ?? 'zh-CN',
      license: json['license'] as String? ?? '',
      mediaKind: json['mediaKind'] as String? ?? 'audio',
      audioAsset: json['audioAsset'] as String,
      audioUrl: json['audioUrl'] as String? ?? '',
      durationMs: (json['durationMs'] as num).toInt(),
      placeholderAudio: json['placeholderAudio'] as bool? ?? false,
      swapNote: json['swapNote'] as String? ?? '',
      lines: rawLines
          .map((e) => StarterSampleLine.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
    );
  }

  final int schemaVersion;
  final String id;
  final String title;
  final String titleZh;
  final String description;
  final String descriptionZh;
  final String language;
  final String translationLanguage;
  final String license;
  final String mediaKind;
  final String audioAsset;
  final String audioUrl;
  final int durationMs;
  final bool placeholderAudio;
  final String swapNote;
  final List<StarterSampleLine> lines;

  String titleForLocale(String localeTag) =>
      _isChinese(localeTag) ? titleZh : title;

  String descriptionForLocale(String localeTag) =>
      _isChinese(localeTag) ? descriptionZh : description;

  List<TranscriptLine> toPrimaryTranscriptLines() => [
    for (final line in lines) line.toPrimaryTranscriptLine(),
  ];

  List<TranscriptLine> toSecondaryTranscriptLines(String localeTag) => [
    for (final line in lines)
      if (line.toSecondaryTranscriptLine(localeTag) case final cue?) cue,
  ];
}

Map<String, String> _stringMap(Object? raw) {
  if (raw is! Map) return const {};
  return {
    for (final entry in raw.entries)
      if (entry.key is String && entry.value is String)
        entry.key as String: entry.value as String,
  };
}

bool _isChinese(String localeTag) =>
    localeTag.toLowerCase().replaceAll('_', '-').startsWith('zh');

String? _lookupLocalized(Map<String, String> map, String localeTag) {
  if (map.isEmpty) return null;
  final normalized = localeTag.replaceAll('_', '-');
  if (map[normalized] case final exact?) return exact;
  final base = normalized.split('-').first.toLowerCase();
  for (final entry in map.entries) {
    if (entry.key.toLowerCase().replaceAll('_', '-').split('-').first == base) {
      return entry.value;
    }
  }
  return null;
}
