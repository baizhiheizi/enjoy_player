/// Display locale canonicalization and device-locale resolution.
library;

import 'package:enjoy_player/domain/language_descriptor.dart';
import 'package:material_ui/material_ui.dart';

/// Default UI locale when none is stored and not overridden by profile.
const Locale kAppDefaultDisplayLocale = Locale('zh', 'CN');

/// Selectable app UI locales (Material [Locale] → BCP-47 via `localeToBcp47`)
/// — descriptor rows carrying `display: true`, in table order (ADR-0090,
/// ADR-0115).
final List<Locale> kAppDisplayLocales = <Locale>[
  for (final row in kLanguageDescriptorRows)
    if (row.display) _localeForBcp47Tag(row.tag),
];

Locale _localeForBcp47Tag(String tag) {
  final parts = splitLanguageTag(tag);
  return parts.length >= 2
      ? Locale(parts[0].toLowerCase(), parts[1].toUpperCase())
      : Locale(parts[0].toLowerCase());
}

String localeToBcp47(Locale locale) => locale.toLanguageTag();

({String language, String? region}) _displayCandidateParts(String raw) {
  final parts = splitLanguageTag(normalizeLanguageAlias(raw.trim()));
  final language = parts.first.toLowerCase();
  String? region;
  if (parts.length >= 2) {
    final second = parts[1];
    final rest = parts.skip(2);
    region = _isScriptSubtag(second)
        ? (rest.isEmpty ? null : rest.first.toUpperCase())
        : second.toUpperCase();
    if (region != null && !_isRegionSubtag(region)) region = null;
  }
  return (language: language, region: region);
}

bool _isScriptSubtag(String part) =>
    part.length == 4 && part.codeUnits.every((unit) => _isAsciiAlpha(unit));

bool _isRegionSubtag(String part) =>
    part.length == 2 && part.codeUnits.every((unit) => _isAsciiAlpha(unit));

bool _isAsciiAlpha(int unit) =>
    (unit >= 0x41 && unit <= 0x5A) || (unit >= 0x61 && unit <= 0x7A);

/// Maps [raw] to a supported display locale, or [kAppDefaultDisplayLocale].
///
/// Exact language+region wins, then the first display locale sharing the
/// language (`ar-SA` / `ar` → `ar-EG`, `zh-TW` → `zh-CN`).
Locale displayLocaleFromRawOrDefault(String? raw) {
  if (raw == null || raw.trim().isEmpty) return kAppDefaultDisplayLocale;
  final candidate = _displayCandidateParts(raw);
  for (final loc in kAppDisplayLocales) {
    if (loc.languageCode == candidate.language &&
        (loc.countryCode ?? '') == (candidate.region ?? '')) {
      return loc;
    }
  }
  for (final loc in kAppDisplayLocales) {
    if (loc.languageCode == candidate.language) return loc;
  }
  return kAppDefaultDisplayLocale;
}

/// The display locale a fresh install should start in, given the device's
/// ordered locales (`PlatformDispatcher.locales`).
Locale resolveDisplayLocaleForDeviceLocales(Iterable<Locale> deviceLocales) {
  final devices = deviceLocales
      .map(
        (locale) => _displayCandidateParts(
          locale.countryCode == null
              ? locale.languageCode
              : '${locale.languageCode}-${locale.countryCode}',
        ),
      )
      .toList(growable: false);
  for (final device in devices) {
    for (final loc in kAppDisplayLocales) {
      if (loc.languageCode == device.language &&
          (loc.countryCode ?? '') == (device.region ?? '')) {
        return loc;
      }
    }
  }
  for (final device in devices) {
    for (final loc in kAppDisplayLocales) {
      if (loc.languageCode == device.language) return loc;
    }
  }
  return kAppDefaultDisplayLocale;
}

/// `MaterialApp.localeResolutionCallback`: canonicalizes [deviceLocale] onto
/// [kAppDisplayLocales] while returning a member of [supportedLocales].
Locale resolveSupportedDisplayLocale(
  Locale? deviceLocale,
  Iterable<Locale> supportedLocales,
) {
  final supported = supportedLocales.toList(growable: false);
  if (supported.isEmpty) return kAppDefaultDisplayLocale;
  Locale? supportedFormOf(Locale display) {
    if (supported.contains(display)) return display;
    final bare = Locale(display.languageCode);
    return supported.contains(bare) ? bare : null;
  }

  final candidates = <Locale>[
    for (final loc in kAppDisplayLocales) ?supportedFormOf(loc),
  ];
  final displayByForm = <Locale, Locale>{
    for (final loc in kAppDisplayLocales) ?supportedFormOf(loc): loc,
  };
  if (deviceLocale != null) {
    final wanted = _displayCandidateParts(
      deviceLocale.countryCode == null
          ? deviceLocale.languageCode
          : '${deviceLocale.languageCode}-${deviceLocale.countryCode}',
    );
    for (final form in candidates) {
      final loc = displayByForm[form]!;
      if (loc.languageCode == wanted.language &&
          (loc.countryCode ?? '') == (wanted.region ?? '')) {
        return form;
      }
    }
    for (final form in candidates) {
      if (displayByForm[form]!.languageCode == wanted.language) return form;
    }
  }
  final defaultForm = supportedFormOf(kAppDefaultDisplayLocale);
  return defaultForm ?? supported.first;
}
