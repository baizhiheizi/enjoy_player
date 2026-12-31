/// Pure domain models for pronunciation checkups (`speech_dna`).
library;

import 'package:enjoy_player/core/json/json_cast.dart';

enum SpeechDnaStatus {
  insufficientSample('insufficient_sample'),
  ready('ready');

  const SpeechDnaStatus(this.wireValue);

  final String wireValue;

  static SpeechDnaStatus fromWire(Object? raw) {
    final normalized = stringOrNull(raw);
    return normalized == SpeechDnaStatus.ready.wireValue
        ? SpeechDnaStatus.ready
        : SpeechDnaStatus.insufficientSample;
  }
}

enum SpeechDnaRoundStatus {
  inProgress('in_progress'),
  completed('completed'),
  unknown('unknown');

  const SpeechDnaRoundStatus(this.wireValue);

  final String wireValue;

  static SpeechDnaRoundStatus fromWire(Object? raw) {
    return switch (stringOrNull(raw)) {
      'completed' => SpeechDnaRoundStatus.completed,
      'in_progress' || 'active' || 'pending' => SpeechDnaRoundStatus.inProgress,
      _ => SpeechDnaRoundStatus.unknown,
    };
  }
}

final class SpeechDnaWeakWord {
  const SpeechDnaWeakWord({
    required this.word,
    this.ipa,
    this.score,
    this.recordingUrl,
  });

  factory SpeechDnaWeakWord.fromJson(JsonMap json) => SpeechDnaWeakWord(
    word: _nonEmptyString(json['word']) ?? '',
    ipa: _nonEmptyString(json['ipa']),
    score: numOrNull(json['score'])?.toDouble(),
    recordingUrl: _nonEmptyString(json['recordingUrl']),
  );

  final String word;
  final String? ipa;
  final double? score;
  final String? recordingUrl;
}

final class SpeechDnaFocus {
  const SpeechDnaFocus({
    required this.phoneme,
    this.ipaHint,
    this.ewmaScore,
    this.sampleCount = 0,
    this.weakWords = const [],
  });

  factory SpeechDnaFocus.fromJson(JsonMap json) => SpeechDnaFocus(
    phoneme: _nonEmptyString(json['phoneme']) ?? '',
    ipaHint: _nonEmptyString(json['ipaHint']),
    ewmaScore: numOrNull(json['ewmaScore'])?.toDouble(),
    sampleCount: intOrZero(json['sampleCount']),
    weakWords: _parseWeakWords(json['weakWords']),
  );

  final String phoneme;
  final String? ipaHint;
  final double? ewmaScore;
  final int sampleCount;
  final List<SpeechDnaWeakWord> weakWords;
}

const Object _unset = Object();

final class SpeechDnaDrill {
  const SpeechDnaDrill({
    required this.index,
    required this.sentence,
    this.targetWords = const [],
    this.tip,
    this.completed = false,
    this.score,
  });

  factory SpeechDnaDrill.fromJson(JsonMap json, {required int fallbackIndex}) =>
      SpeechDnaDrill(
        index: intFromJson(json['index']) ?? fallbackIndex,
        sentence: _nonEmptyString(json['sentence']) ?? '',
        targetWords: _parseStringList(json['targetWords']),
        tip: _nonEmptyString(json['tip']),
        completed: json['completed'] == true,
        score: numOrNull(json['score'])?.toDouble(),
      );

  final int index;
  final String sentence;
  final List<String> targetWords;
  final String? tip;
  final bool completed;
  final double? score;

  SpeechDnaDrill copyWith({bool? completed, Object? score = _unset}) =>
      SpeechDnaDrill(
        index: index,
        sentence: sentence,
        targetWords: targetWords,
        tip: tip,
        completed: completed ?? this.completed,
        score: identical(score, _unset)
            ? this.score
            : (score as num?)?.toDouble(),
      );

  /// Serializes the drill update payload while preserving [index].
  JsonMap toPatchJson() => <String, dynamic>{
    'index': index,
    'completed': completed,
    if (score != null) 'score': score,
  };
}

final class SpeechDnaRound {
  const SpeechDnaRound({
    required this.id,
    this.language = 'en-US',
    required this.targetPhoneme,
    required this.status,
    this.baselineScore,
    this.retestScore,
    this.delta,
    this.baselineRecordingUrl,
    this.retestRecordingUrl,
    this.drills = const [],
    this.retestSentence,
    this.weakWords = const [],
    this.completedAt,
  });

  factory SpeechDnaRound.fromJson(JsonMap json) => SpeechDnaRound(
    id: json['id']?.toString() ?? '',
    language: _nonEmptyString(json['language']) ?? 'en-US',
    targetPhoneme: _nonEmptyString(json['targetPhoneme']) ?? '',
    status: SpeechDnaRoundStatus.fromWire(json['status']),
    baselineScore: numOrNull(json['baselineScore'])?.toDouble(),
    retestScore: numOrNull(json['retestScore'])?.toDouble(),
    delta: numOrNull(json['delta'])?.toDouble(),
    baselineRecordingUrl: _nonEmptyString(json['baselineRecordingUrl']),
    retestRecordingUrl: _nonEmptyString(json['retestRecordingUrl']),
    drills: _parseDrills(json['drillsJson']),
    retestSentence: _nonEmptyString(json['retestSentence']),
    weakWords: _parseWeakWords(json['weakWordsJson']),
    completedAt: _parseDateTime(json['completedAt']),
  );

  final String id;
  final String language;
  final String targetPhoneme;
  final SpeechDnaRoundStatus status;
  final double? baselineScore;
  final double? retestScore;
  final double? delta;
  final String? baselineRecordingUrl;
  final String? retestRecordingUrl;
  final List<SpeechDnaDrill> drills;
  final String? retestSentence;
  final List<SpeechDnaWeakWord> weakWords;
  final DateTime? completedAt;

  bool get isCompleted => status == SpeechDnaRoundStatus.completed;

  double? get effectiveDelta {
    if (delta != null) return delta;
    if (baselineScore != null && retestScore != null) {
      return retestScore! - baselineScore!;
    }
    return null;
  }

  int get completedDrillCount =>
      drills.where((drill) => drill.completed).length;

  SpeechDnaRound copyWith({
    SpeechDnaRoundStatus? status,
    Object? retestScore = _unset,
    Object? delta = _unset,
    Object? retestRecordingUrl = _unset,
    List<SpeechDnaDrill>? drills,
    Object? completedAt = _unset,
  }) => SpeechDnaRound(
    id: id,
    language: language,
    targetPhoneme: targetPhoneme,
    status: status ?? this.status,
    baselineScore: baselineScore,
    retestScore: identical(retestScore, _unset)
        ? this.retestScore
        : (retestScore as num?)?.toDouble(),
    delta: identical(delta, _unset) ? this.delta : (delta as num?)?.toDouble(),
    baselineRecordingUrl: baselineRecordingUrl,
    retestRecordingUrl: identical(retestRecordingUrl, _unset)
        ? this.retestRecordingUrl
        : retestRecordingUrl as String?,
    drills: drills ?? this.drills,
    retestSentence: retestSentence,
    weakWords: weakWords,
    completedAt: identical(completedAt, _unset)
        ? this.completedAt
        : completedAt as DateTime?,
  );
}

final class SpeechDnaOverview {
  const SpeechDnaOverview({
    required this.status,
    required this.language,
    this.currentSamples = 0,
    this.requiredSamples = 0,
    this.focus,
    this.activeRound,
    this.history = const [],
  });

  factory SpeechDnaOverview.fromJson(JsonMap json) {
    final focusMap = castJsonObjectOrNull(json['focus']);
    final activeRoundMap = castJsonObjectOrNull(json['activeRound']);
    return SpeechDnaOverview(
      status: SpeechDnaStatus.fromWire(json['status']),
      language: _nonEmptyString(json['language']) ?? 'en-US',
      currentSamples: intOrZero(json['currentSamples']),
      requiredSamples: intOrZero(json['requiredSamples']),
      focus: focusMap == null ? null : SpeechDnaFocus.fromJson(focusMap),
      activeRound: activeRoundMap == null
          ? null
          : SpeechDnaRound.fromJson(activeRoundMap),
      history: _parseRounds(json['history']),
    );
  }

  final SpeechDnaStatus status;
  final String language;
  final int currentSamples;
  final int requiredSamples;
  final SpeechDnaFocus? focus;
  final SpeechDnaRound? activeRound;
  final List<SpeechDnaRound> history;

  bool get isReady => status == SpeechDnaStatus.ready;

  bool get shouldShowHomeEntry => isReady || activeRound != null;
}

final class SpeechDnaIngestItem {
  const SpeechDnaIngestItem({
    required this.phoneme,
    required this.word,
    required this.score,
  });

  final String phoneme;
  final String word;
  final num score;

  JsonMap toJson() => <String, dynamic>{
    'phoneme': phoneme,
    'word': word,
    'score': score,
  };
}

final class SpeechDnaIngestResult {
  const SpeechDnaIngestResult({
    required this.ingestedCount,
    required this.language,
    required this.status,
    required this.currentSamples,
  });

  factory SpeechDnaIngestResult.fromJson(JsonMap json) => SpeechDnaIngestResult(
    ingestedCount: intOrZero(json['ingestedCount']),
    language: _nonEmptyString(json['language']) ?? 'en-US',
    status: SpeechDnaStatus.fromWire(json['status']),
    currentSamples: intOrZero(json['currentSamples']),
  );

  final int ingestedCount;
  final String language;
  final SpeechDnaStatus status;
  final int currentSamples;
}

String? _nonEmptyString(Object? value) {
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

DateTime? _parseDateTime(Object? value) {
  if (value is! String || value.isEmpty) return null;
  return DateTime.tryParse(value)?.toLocal();
}

List<String> _parseStringList(Object? raw) {
  if (raw is! List) return const [];
  return [
    for (final entry in raw)
      if (entry is String && entry.trim().isNotEmpty) entry.trim(),
  ];
}

List<SpeechDnaWeakWord> _parseWeakWords(Object? raw) {
  if (raw is! List) return const [];
  final words = <SpeechDnaWeakWord>[];
  for (final entry in raw) {
    final map = castJsonObjectOrNull(entry);
    if (map == null) continue;
    final parsed = SpeechDnaWeakWord.fromJson(map);
    if (parsed.word.isNotEmpty) words.add(parsed);
  }
  return words;
}

List<SpeechDnaDrill> _parseDrills(Object? raw) {
  if (raw is! List) return const [];
  final drills = <SpeechDnaDrill>[];
  for (var i = 0; i < raw.length; i++) {
    final map = castJsonObjectOrNull(raw[i]);
    if (map == null) continue;
    drills.add(SpeechDnaDrill.fromJson(map, fallbackIndex: i));
  }
  return drills;
}

List<SpeechDnaRound> _parseRounds(Object? raw) {
  if (raw is! List) return const [];
  final rounds = <SpeechDnaRound>[];
  for (final entry in raw) {
    final map = castJsonObjectOrNull(entry);
    if (map == null) continue;
    rounds.add(SpeechDnaRound.fromJson(map));
  }
  return rounds;
}
