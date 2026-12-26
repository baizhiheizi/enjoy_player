/// Worker `/dictionary/query` result (camelCase JSON).
library;

import 'package:enjoy_player/core/json/json_cast.dart';

final class DictionaryResult {
  const DictionaryResult({
    required this.word,
    required this.sourceLanguage,
    required this.targetLanguage,
    this.lemma,
    this.ipa,
    required this.senses,
  });

  factory DictionaryResult.fromJson(JsonMap json) {
    final sensesRaw = json['senses'] as List<Object?>? ?? const <Object?>[];
    return DictionaryResult(
      word: json['word'] as String? ?? '',
      sourceLanguage: json['sourceLanguage'] as String? ?? '',
      targetLanguage: json['targetLanguage'] as String? ?? '',
      lemma: json['lemma'] as String?,
      ipa: json['ipa'] as String?,
      senses: sensesRaw
          .map(castJsonObjectOrNull)
          .whereType<JsonMap>()
          .map(DictionarySense.fromJson)
          .toList(),
    );
  }

  final String word;
  final String sourceLanguage;
  final String targetLanguage;
  final String? lemma;
  final String? ipa;
  final List<DictionarySense> senses;

  JsonMap toJson() => {
    'word': word,
    'sourceLanguage': sourceLanguage,
    'targetLanguage': targetLanguage,
    if (lemma != null) 'lemma': lemma,
    if (ipa != null) 'ipa': ipa,
    'senses': senses.map((s) => s.toJson()).toList(),
  };
}

final class DictionarySense {
  const DictionarySense({
    required this.definition,
    this.translation,
    this.partOfSpeech,
    this.examples,
    this.notes,
  });

  factory DictionarySense.fromJson(JsonMap json) {
    final ex = json['examples'] as List<Object?>?;
    return DictionarySense(
      definition: json['definition'] as String? ?? '',
      translation: json['translation'] as String?,
      partOfSpeech: json['partOfSpeech'] as String?,
      notes: json['notes'] as String?,
      examples: ex
          ?.map(castJsonObjectOrNull)
          .whereType<JsonMap>()
          .map(DictionaryExample.fromJson)
          .toList(),
    );
  }

  final String definition;
  final String? translation;
  final String? partOfSpeech;
  final List<DictionaryExample>? examples;
  final String? notes;

  JsonMap toJson() => {
    'definition': definition,
    if (translation != null) 'translation': translation,
    if (partOfSpeech != null) 'partOfSpeech': partOfSpeech,
    if (examples != null) 'examples': examples!.map((e) => e.toJson()).toList(),
    if (notes != null) 'notes': notes,
  };
}

final class DictionaryExample {
  const DictionaryExample({required this.source, this.target});

  factory DictionaryExample.fromJson(JsonMap json) {
    return DictionaryExample(
      source: json['source'] as String? ?? '',
      target: json['target'] as String?,
    );
  }

  final String source;
  final String? target;

  JsonMap toJson() => {'source': source, if (target != null) 'target': target};
}
