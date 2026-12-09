/// Shared Azure TTS request preamble: trimmed text plus the mapped locale.
library;

import 'package:enjoy_player/data/api/api_exception.dart';
import 'package:enjoy_player/features/ai/data/azure_language_mapper.dart';
import 'package:enjoy_player/features/ai/domain/models/tts_request.dart';

/// Builds the failure a caller raises for a language Azure cannot synthesize.
typedef UnsupportedTtsLanguageFailure = Object Function(String language);

/// Returns the trimmed [TtsRequest.text] and its Azure locale.
///
/// Throws the shared empty-text [ApiException], and for a language
/// [mapTranscriptLanguageToAzure] cannot map, whatever [onUnsupportedLanguage]
/// returns — so each caller keeps its own failure style.
({String text, String azureLanguage}) resolveAzureTtsInput(
  TtsRequest request, {
  required UnsupportedTtsLanguageFailure onUnsupportedLanguage,
}) {
  final text = request.text.trim();
  if (text.isEmpty) {
    throw const ApiException(
      message: 'TTS input text is empty',
      statusCode: 400,
    );
  }
  final azureLanguage = mapTranscriptLanguageToAzure(request.language);
  if (azureLanguage == null) throw onUnsupportedLanguage(request.language);
  return (text: text, azureLanguage: azureLanguage);
}
