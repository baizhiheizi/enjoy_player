/// Locale- and currency-aware amount formatting shared by subscription and
/// credits purchase surfaces.
library;

import 'package:enjoy_player/core/format/cached_number_format.dart';

/// Normalizes an ISO-4217 currency code, falling back to `'USD'` when null or
/// empty.
String normalizeCurrencyCode(String? currency) {
  final trimmed = currency?.trim();
  if (trimmed == null || trimmed.isEmpty) return 'USD';
  return trimmed.toUpperCase();
}

String? _explicitCurrencySymbol(String code) {
  return switch (code) {
    'USD' => r'$',
    'SGD' => r'S$',
    'EUR' => '€',
    'GBP' => '£',
    'JPY' => '¥',
    'CNY' || 'RMB' => '¥',
    _ => null,
  };
}

/// Formats [amount] with an unambiguous symbol or ISO code for [currency]
/// (defaulting to `'USD'`), honouring [locale].
String formatCurrencyAmount(num amount, {String? currency, String? locale}) {
  final code = normalizeCurrencyCode(currency);
  final symbol = _explicitCurrencySymbol(code) ?? '$code ';
  return cachedCurrency(
    locale: locale,
    name: code,
    symbol: symbol,
  ).format(amount);
}

/// Formats a decimal string [rawAmount] using [formatCurrencyAmount] when
/// numeric, or falls back to prefixing the resolved currency symbol.
String formatCurrencyAmountString(
  String rawAmount, {
  String? currency,
  String? locale,
}) {
  final trimmed = rawAmount.trim();
  final parsed = num.tryParse(trimmed);
  if (parsed != null) {
    return formatCurrencyAmount(parsed, currency: currency, locale: locale);
  }
  final code = normalizeCurrencyCode(currency);
  final symbol = _explicitCurrencySymbol(code) ?? '$code ';
  return '$symbol$trimmed';
}
