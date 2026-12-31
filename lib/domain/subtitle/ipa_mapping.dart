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

const Set<String> _sOnsetSeconds = {
  'p',
  't',
  'k',
  'm',
  'n',
  'l',
  'w',
  'f',
  'j',
};
const Set<String> _sClusterStops = {'p', 't', 'k'};
const Set<String> _liquidOrGlide = {'r', 'l', 'w', 'j'};
const Set<String> _twoConsonantOnsetFirsts = {
  'p',
  'b',
  't',
  'd',
  'k',
  'g',
  'f',
  'v',
  'θ',
  'ʃ',
};

bool _isValidTwoConsonantOnset(String c1, String c2) {
  if (c1 == 's') return _sOnsetSeconds.contains(c2);
  if ((c1 == 't' || c1 == 'd') && c2 == 'l') return false;
  if (c2 == 'w') {
    return c1 == 't' || c1 == 'd' || c1 == 'k' || c1 == 'g' || c1 == 'θ';
  }
  if (c2 == 'l') {
    return c1 == 'p' || c1 == 'b' || c1 == 'k' || c1 == 'g' || c1 == 'f';
  }
  if (c2 == 'r') return _twoConsonantOnsetFirsts.contains(c1) && c1 != 'v';
  if (c2 == 'j') {
    return _twoConsonantOnsetFirsts.contains(c1) ||
        c1 == 'm' ||
        c1 == 'n' ||
        c1 == 'h';
  }
  final c2IsLiquidOrGlide =
      _trills.contains(c2) ||
      _approximants.contains(c2) ||
      _lateralApproximants.contains(c2);
  return c2IsLiquidOrGlide && _twoConsonantOnsetFirsts.contains(c1);
}

int _syllableOnsetStart(List<String> converted, int vowelIndex) {
  var runStart = vowelIndex;
  while (runStart > 0 && _isConsonantToken(converted[runStart - 1])) {
    runStart--;
  }
  final clusterLen = vowelIndex - runStart;
  if (clusterLen == 0) return vowelIndex;
  if (runStart == 0) return 0;
  if (clusterLen >= 3) {
    final c0 = converted[vowelIndex - 3];
    final c1 = converted[vowelIndex - 2];
    final c2 = converted[vowelIndex - 1];
    if (c0 == 's' &&
        _sClusterStops.contains(c1) &&
        _liquidOrGlide.contains(c2)) {
      return vowelIndex - 3;
    }
  }
  if (clusterLen >= 2 &&
      _isValidTwoConsonantOnset(
        converted[vowelIndex - 2],
        converted[vowelIndex - 1],
      )) {
    return vowelIndex - 2;
  }
  return vowelIndex - 1;
}

/// Convert a word's phoneme list to familiar forms, shifting stress from a
/// marked vowel onto the onset of its syllable without splitting consonant
/// onset clusters.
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

    if (isVowel && mark != null) {
      final target = _syllableOnsetStart(converted, i);
      if (target >= 0 &&
          target < converted.length &&
          converted[target].isNotEmpty) {
        converted[target] = '$mark${converted[target]}';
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
