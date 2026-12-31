/// Familiar-form IPA mapping (ported from Enjoy `@enjoy/utils/ipa`).
///
/// Tokenizes concatenated eSpeak phone chunks and remaps uncommon phonemes
/// to teaching-friendly forms. UI-free; no Flutter imports.
library;

import 'package:enjoy_player/domain/subtitle/ipa_tables.dart';

export 'ipa_tables.dart';

/// U+02C8 PRIMARY STRESS MARK.
const int _primaryStressMark = 0x02c8;

/// U+02CC SECONDARY STRESS MARK.
const int _secondaryStressMark = 0x02cc;

/// U+02D0 LENGTH MARK.
const int _longLengthMark = 0x02d0;

List<String>? _phonemeKeysCache;
Map<int, List<String>>? _phonemeKeysByFirstCodeUnitCache;
List<String>? _allConsonantsCache;
List<String>? _allVowelsCache;
Set<String>? _consonantSet;
Set<String>? _vowelSet;
Set<String>? _trillSet;
Set<String>? _approximantSet;
Set<String>? _lateralApproximantSet;

List<String> get _allConsonants {
  return _allConsonantsCache ??= kIpaConsonants.values
      .expand((e) => e)
      .toList(growable: false);
}

List<String> get _allVowels {
  return _allVowelsCache ??= kIpaVowels.values
      .expand((e) => e)
      .toList(growable: false);
}

List<String> get _phonemeKeys {
  if (_phonemeKeysCache != null) return _phonemeKeysCache!;
  final keys = <String>{
    ...kIpaMappings.keys,
    ..._allConsonants,
    ..._allVowels,
  }.toList()..sort((a, b) => b.length.compareTo(a.length));
  return _phonemeKeysCache = keys;
}

Set<String> get _consonants => _consonantSet ??= _allConsonants.toSet();

Set<String> get _vowels => _vowelSet ??= _allVowels.toSet();

Set<String> get _trills => _trillSet ??= kIpaConsonants['trill']!.toSet();
Set<String> get _approximants =>
    _approximantSet ??= kIpaConsonants['approximant']!.toSet();
Set<String> get _lateralApproximants =>
    _lateralApproximantSet ??= kIpaConsonants['lateralApproximant']!.toSet();

/// Phoneme keys bucketed by their first code unit, every bucket keeping the
/// longest-first order of [_phonemeKeys].
Map<int, List<String>> get _phonemeKeysByFirstCodeUnit {
  final cached = _phonemeKeysByFirstCodeUnitCache;
  if (cached != null) return cached;
  final byFirst = <int, List<String>>{};
  for (final key in _phonemeKeys) {
    byFirst.putIfAbsent(key.codeUnitAt(0), () => <String>[]).add(key);
  }
  return _phonemeKeysByFirstCodeUnitCache = byFirst;
}

bool _isStressMark(int codeUnit) =>
    codeUnit == _primaryStressMark || codeUnit == _secondaryStressMark;

bool _isLengthMark(int codeUnit) =>
    codeUnit == _longLengthMark || codeUnit == 0x003a;

/// Index of the first stress mark in [value], or -1 when there is none.
int _stressMarkIndex(String value) {
  final units = value.codeUnits;
  for (var i = 0; i < units.length; i++) {
    if (_isStressMark(units[i])) return i;
  }
  return -1;
}

/// [value] without any stress mark.
String _stripStressMarks(String value) {
  final units = value.codeUnits;
  var found = false;
  for (final unit in units) {
    if (_isStressMark(unit)) {
      found = true;
      break;
    }
  }
  if (!found) return value;
  final buffer = StringBuffer();
  for (final unit in units) {
    if (!_isStressMark(unit)) buffer.writeCharCode(unit);
  }
  return buffer.toString();
}

/// Whether [value], ignoring stress marks, starts with a catalog entry.
bool _matchesCatalog(String value, List<String> catalog, Set<String> exact) {
  final clean = _stripStressMarks(value);
  if (exact.contains(clean)) return true;
  for (final entry in catalog) {
    if (clean.startsWith(entry)) return true;
  }
  return false;
}

bool _isConsonantToken(String value) =>
    _matchesCatalog(value, _allConsonants, _consonants);

bool _isVowelToken(String value) => _matchesCatalog(value, _allVowels, _vowels);

String? _matchPhonemeAt(String ipa, int index) {
  if (index >= ipa.length) return null;
  final candidates = _phonemeKeysByFirstCodeUnit[ipa.codeUnitAt(index)];
  if (candidates == null) return null;
  for (final key in candidates) {
    if (ipa.startsWith(key, index)) return key;
  }
  return null;
}

/// Split a (possibly concatenated) IPA string into phoneme tokens.
List<String> tokenizeIpaPhonemes(String ipa) {
  final tokens = <String>[];
  final units = ipa.codeUnits;
  var i = 0;
  while (i < units.length) {
    final unit = units[i];
    if (_isStressMark(unit)) {
      final ch = String.fromCharCode(unit);
      var j = i + 1;
      while (j < units.length && _isLengthMark(units[j])) {
        j++;
      }
      if (j >= units.length) {
        i++;
        continue;
      }
      final key = _matchPhonemeAt(ipa, j);
      if (key != null) {
        tokens.add('$ch$key');
        i = j + key.length;
      } else {
        tokens.add('$ch${String.fromCharCode(units[j])}');
        i = j + 1;
      }
      continue;
    }

    if (_isLengthMark(unit)) {
      i++;
      continue;
    }

    final key = _matchPhonemeAt(ipa, i);
    if (key != null) {
      tokens.add(key);
      i += key.length;
    } else {
      tokens.add(String.fromCharCode(unit));
      i++;
    }
  }
  return tokens;
}

/// Map a single phoneme through [kIpaMappings].
String convertIpaToNormal(
  String ipa, {
  Map<String, String> mappings = kIpaMappings,
  bool marked = false,
}) {
  final index = _stressMarkIndex(ipa);
  final mark = index < 0 ? null : ipa[index];
  final cleanIpa = index < 0
      ? ipa
      : ipa.substring(0, index) + ipa.substring(index + 1);
  final converted = mappings[cleanIpa] ?? cleanIpa;
  if (mark != null && marked) return '$mark$converted';
  return converted;
}

/// Convert a word's phoneme list to familiar forms, shifting stress from a
/// marked vowel onto a preceding consonant when appropriate.
List<String> convertWordIpaToNormal(
  List<String> ipas, {
  Map<String, String> mappings = kIpaMappings,
}) {
  final converted = <String>[];
  for (var i = 0; i < ipas.length; i++) {
    final ipa = ipas[i];
    converted.add(convertIpaToNormal(ipa, mappings: mappings, marked: false));

    final isVowel = _isVowelToken(ipa);
    final markIndex = _stressMarkIndex(ipa);
    final mark = markIndex < 0 ? null : ipa[markIndex];

    var j = i - 1;
    for (; j > 0 && j > i - 2; j--) {
      final cur = converted[j];
      if (_isConsonantToken(cur) &&
          !_trills.contains(cur) &&
          !_approximants.contains(cur) &&
          !_lateralApproximants.contains(cur)) {
        break;
      }
      if (_isConsonantToken(cur) && !_isConsonantToken(converted[j - 1])) {
        break;
      }
    }

    if (isVowel && mark != null) {
      if (j >= 0 &&
          j < converted.length &&
          converted[j].isNotEmpty &&
          _isConsonantToken(converted[j])) {
        converted[j] = '$mark${converted[j]}';
      } else {
        converted[i] = '$mark${converted[i]}';
      }
    }
  }
  return converted;
}

/// Join phone labels into a familiar IPA string for display.
/// Skips empty phones and DTW placeholders (`?`).
String formatPhonesAsFamiliarIpa(List<String> phones) {
  final filtered = [
    for (final s in phones)
      if (s.isNotEmpty && s != '?') s,
  ];
  if (filtered.isEmpty) return '';
  final tokens = filtered.expand(tokenizeIpaPhonemes).toList(growable: false);
  return convertWordIpaToNormal(tokens).where((s) => s.isNotEmpty).join();
}
