import 'dart:async';

import 'package:enjoy_player/features/ai/domain/capabilities/translation_capability.dart';
import 'package:enjoy_player/features/ai/domain/models/translation_result.dart';

/// Controllable [TranslationCapability] supporting queued completion gates and
/// transient failures.
class FakeTranslationCapability implements TranslationCapability {
  FakeTranslationCapability({this.prefix = 'ZH:'});

  final String prefix;
  final List<String> calls = <String>[];
  final List<Completer<void>> _delays = <Completer<void>>[];
  Exception? errorToThrow;
  int errorCount = 0;

  Completer<void> delayNext() {
    final gate = Completer<void>();
    _delays.add(gate);
    return gate;
  }

  @override
  Future<TranslationResult> translate({
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
    bool? forceRefresh,
  }) async {
    calls.add(text);
    if (_delays.isNotEmpty) {
      await _delays.removeAt(0).future;
    }
    if (errorToThrow != null && errorCount > 0) {
      errorCount--;
      throw errorToThrow!;
    }
    return TranslationResult(
      translatedText: '$prefix$text',
      sourceLanguage: sourceLanguage,
      targetLanguage: targetLanguage,
    );
  }
}
