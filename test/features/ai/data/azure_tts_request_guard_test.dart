import 'package:enjoy_player/data/api/api_exception.dart';
import 'package:enjoy_player/features/ai/data/azure_tts_request_guard.dart';
import 'package:enjoy_player/features/ai/domain/models/tts_request.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Sentinel implements Exception {
  const _Sentinel(this.language);

  final String language;
}

Object _failWith(String language) => _Sentinel(language);

void main() {
  group('resolveAzureTtsInput', () {
    test('returns the trimmed text and the mapped Azure locale', () {
      final input = resolveAzureTtsInput(
        const TtsRequest(text: '  Hello  ', language: 'en'),
        onUnsupportedLanguage: _failWith,
      );

      expect(input.text, 'Hello');
      expect(input.azureLanguage, 'en-US');
    });

    test('keeps a locale that is already Azure-shaped', () {
      final input = resolveAzureTtsInput(
        const TtsRequest(text: 'Hallo', language: 'de-DE'),
        onUnsupportedLanguage: _failWith,
      );

      expect(input.azureLanguage, 'de-DE');
    });

    test('throws the shared empty-text ApiException for blank text', () {
      for (final text in <String>['', '   ', '\n\t']) {
        expect(
          () => resolveAzureTtsInput(
            TtsRequest(text: text, language: 'en'),
            onUnsupportedLanguage: _failWith,
          ),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 400)
                .having((e) => e.message, 'message', 'TTS input text is empty'),
          ),
          reason: 'text="$text"',
        );
      }
    });

    test('raises the caller failure for an unmapped language', () {
      expect(
        () => resolveAzureTtsInput(
          const TtsRequest(text: 'Hello', language: 'xx'),
          onUnsupportedLanguage: _failWith,
        ),
        throwsA(isA<_Sentinel>().having((e) => e.language, 'language', 'xx')),
      );
    });
  });
}
