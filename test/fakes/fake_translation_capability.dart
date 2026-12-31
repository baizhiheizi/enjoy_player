import 'dart:async';

import 'package:enjoy_player/features/ai/domain/capabilities/translation_capability.dart';
import 'package:enjoy_player/features/ai/domain/models/translation_result.dart';

/// Controllable [TranslationCapability] supporting queued completion gates and
/// transient failures.
class FakeTranslationCapability implements TranslationCapability {
  FakeTranslationCapability({
    this.prefix = 'ZH:',
    this.throwOnTranslate = false,
    this.unimplemented = false,
    this.fixedText,
    this.fixedTargetLanguage,
  });

  final String prefix;
  bool throwOnTranslate;
  final bool unimplemented;
  final String? fixedText;
  final String? fixedTargetLanguage;
  final List<String> calls = <String>[];
  final List<Completer<void>> _delays = <Completer<void>>[];
  final List<({int count, Completer<void> completer})> _callWaiters =
      <({int count, Completer<void> completer})>[];
  Exception? errorToThrow;
  int errorCount = 0;

  /// Resolves immediately once [calls] has reached at least [count] entries.
  Future<void> waitForCallCount(
    int count, {
    Duration timeout = const Duration(seconds: 5),
  }) {
    if (calls.length >= count) return Future<void>.value();
    final completer = Completer<void>();
    _callWaiters.add((count: count, completer: completer));
    return completer.future.timeout(timeout);
  }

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
    _callWaiters.removeWhere((waiter) {
      if (calls.length >= waiter.count) {
        if (!waiter.completer.isCompleted) waiter.completer.complete();
        return true;
      }
      return false;
    });
    if (_delays.isNotEmpty) {
      await _delays.removeAt(0).future;
    }
    if (unimplemented) {
      throw UnimplementedError();
    }
    if (errorToThrow != null && errorCount > 0) {
      errorCount--;
      throw errorToThrow!;
    }
    if (throwOnTranslate) {
      throw StateError('translate boom');
    }
    return TranslationResult(
      translatedText: fixedText ?? '$prefix$text',
      sourceLanguage: sourceLanguage,
      targetLanguage: fixedTargetLanguage ?? targetLanguage,
    );
  }
}
