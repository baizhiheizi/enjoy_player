/// Reads Omarchy's configured desktop language (`~/.config/omarchy/language`).
library;

import 'dart:io';
import 'dart:ui' show Locale;

import 'package:path/path.dart' as p;

/// Parses a language code such as `zh-CN`, `zh_CN`, `ja`, `ko`, `ar`, or `en`.
Locale? parseOmarchyLanguageCode(String raw) {
  final firstLine = raw
      .split('\n')
      .map((line) => line.trim())
      .firstWhere((line) => line.isNotEmpty, orElse: () => '');
  if (firstLine.isEmpty) return null;

  final normalized = firstLine.replaceAll('_', '-');
  final parts = normalized
      .split('-')
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty)
      .toList(growable: false);
  if (parts.isEmpty) return null;

  final language = parts[0].toLowerCase();
  if (!RegExp(r'^[a-z]{2,3}$').hasMatch(language)) {
    return null;
  }
  if (parts.length == 1) {
    return Locale(language);
  }
  final second = parts[1];
  if (second.length == 4 && RegExp(r'^[a-zA-Z]{4}$').hasMatch(second)) {
    final script =
        '${second[0].toUpperCase()}${second.substring(1).toLowerCase()}';
    final country =
        parts.length >= 3 && RegExp(r'^[a-zA-Z]{2}$').hasMatch(parts[2])
        ? parts[2].toUpperCase()
        : null;
    return Locale.fromSubtags(
      languageCode: language,
      scriptCode: script,
      countryCode: country,
    );
  }
  if (RegExp(r'^[a-zA-Z]{2}$').hasMatch(second)) {
    return Locale(language, second.toUpperCase());
  }
  return Locale(language);
}

/// Reads Omarchy's language preference file when running on Linux.
Locale? readOmarchyLanguage({
  String? configHomeOverride,
  String? homeOverride,
  bool? isLinuxOverride,
}) {
  final isLinux = isLinuxOverride ?? Platform.isLinux;
  if (!isLinux) return null;
  final usingOverrides = configHomeOverride != null || homeOverride != null;
  if (!usingOverrides && Platform.environment.containsKey('FLUTTER_TEST')) {
    return null;
  }
  final home = homeOverride ?? Platform.environment['HOME'] ?? '/';
  final configHome =
      configHomeOverride ??
      Platform.environment['XDG_CONFIG_HOME'] ??
      p.join(home, '.config');
  final file = File(p.join(configHome, 'omarchy', 'language'));
  try {
    if (!file.existsSync()) return null;
    return parseOmarchyLanguageCode(file.readAsStringSync());
  } on FileSystemException {
    return null;
  }
}

/// Async counterpart of [readOmarchyLanguage] using non-blocking file I/O.
Future<Locale?> readOmarchyLanguageAsync({
  String? configHomeOverride,
  String? homeOverride,
  bool? isLinuxOverride,
}) async {
  final isLinux = isLinuxOverride ?? Platform.isLinux;
  if (!isLinux) return null;
  final usingOverrides = configHomeOverride != null || homeOverride != null;
  if (!usingOverrides && Platform.environment.containsKey('FLUTTER_TEST')) {
    return null;
  }
  final home = homeOverride ?? Platform.environment['HOME'] ?? '/';
  final configHome =
      configHomeOverride ??
      Platform.environment['XDG_CONFIG_HOME'] ??
      p.join(home, '.config');
  final file = File(p.join(configHome, 'omarchy', 'language'));
  try {
    if (!await file.exists()) return null;
    return parseOmarchyLanguageCode(await file.readAsString());
  } on FileSystemException {
    return null;
  }
}

/// Prepends [omarchyLocale] ahead of [platformLocales] without duplicates.
List<Locale> resolveLinuxDeviceLocales({
  required List<Locale> platformLocales,
  Locale? omarchyLocale,
}) {
  if (omarchyLocale == null) return platformLocales;
  return <Locale>[
    omarchyLocale,
    for (final locale in platformLocales)
      if (locale != omarchyLocale) locale,
  ];
}
