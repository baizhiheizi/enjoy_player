/// Shared score, delta, and date formatters for pronunciation checkups.
library;

import 'package:enjoy_player/core/format/cached_date_format.dart';

String formatSpeechDnaScore(double? score) =>
    score == null ? '—' : '${score.round()}';

String formatSpeechDnaDelta(double? delta) {
  if (delta == null) return '—';
  final rounded = delta.round();
  if (rounded > 0) return '+$rounded';
  return '$rounded';
}

String formatSpeechDnaPhoneme(String phoneme) {
  final trimmed = phoneme.trim();
  if (trimmed.isEmpty) return '';
  if (trimmed.startsWith('/') && trimmed.endsWith('/')) return trimmed;
  return '/$trimmed/';
}

String formatSpeechDnaDate(DateTime? date, String localeTag) {
  if (date == null) return '';
  return cachedDateFormat('yMMMd', localeTag).format(date);
}
