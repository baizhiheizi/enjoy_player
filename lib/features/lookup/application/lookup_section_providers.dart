/// Async data for dictionary lookup sheet sections (cached by Riverpod family
/// and the shared `AiResultCache` hierarchy — see issue #311).
library;

import 'package:enjoy_player/features/ai/domain/models/contextual_translation_result.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/cache/lru_store.dart';
import 'package:enjoy_player/core/riverpod/app_retry_policy.dart';
import 'package:enjoy_player/features/ai/application/ai_cache_fingerprint.dart';
import 'package:enjoy_player/features/ai/application/ai_result_cache.dart';
import 'package:enjoy_player/features/ai/application/ai_services.dart';
import 'package:enjoy_player/features/ai/domain/ai_kind.dart';
import 'package:enjoy_player/features/ai/domain/models/dictionary_result.dart';
import 'package:enjoy_player/features/ai/domain/models/translation_result.dart';
import 'package:enjoy_player/features/lookup/application/lookup_section_params.dart';

export 'lookup_section_params.dart';

part 'lookup_section_providers.g.dart';

final L1Store<LookupTextParams, String> _lookupCacheKeyMemo =
    L1Store<LookupTextParams, String>(capacity: 64);

String _memoizedKey(LookupTextParams params, String Function() compute) {
  final cached = _lookupCacheKeyMemo.peek(params);
  if (cached != null) return cached;
  final key = compute();
  _lookupCacheKeyMemo.put(params, key);
  return key;
}

/// The cache keys for the three lookup sections, derived once: the provider
/// reads through them and force-refresh invalidates through the same one, so
/// a payload drift can never invalidate a different entry than was displayed.
String lookupTranslationCacheKey(LookupTranslationParams params) =>
    _memoizedKey(
      params,
      () => AiCacheFingerprint.fingerprint(
        kind: AiKind.translation.wire,
        payload: {
          'text': params.text,
          'sourceLanguage': params.sourceLanguage,
          'targetLanguage': params.targetLanguage,
        },
      ),
    );

String lookupDictionaryCacheKey(LookupDictionaryParams params) => _memoizedKey(
  params,
  () => AiCacheFingerprint.fingerprint(
    kind: AiKind.dictionary.wire,
    payload: {
      'word': params.text,
      'sourceLanguage': params.sourceLanguage,
      'targetLanguage': params.targetLanguage,
    },
  ),
);

String lookupContextualTranslationCacheKey(LookupContextualParams params) =>
    _memoizedKey(
      params,
      () => AiCacheFingerprint.fingerprint(
        kind: AiKind.contextualTranslation.wire,
        payload: {
          'text': params.text,
          'sourceLanguage': params.sourceLanguage,
          'targetLanguage': params.targetLanguage,
          'context': params.context ?? '',
        },
      ),
    );

final class LookupAttempt<T extends Object> {
  LookupAttempt({
    required this.cache,
    required this.params,
    required this.kind,
    required this.key,
    required this.loader,
  });
  final AiResultCache<T> cache;
  final LookupTextParams params;
  final AiKind kind;
  final String key;
  final Future<T> Function() loader;
  static const timeout = Duration(seconds: 120);
  T? peek() => cache.peek(kind: kind, key: key);
  Future<T> run({
    bool forceRefresh = false,
    void Function(bool)? onPeek,
  }) async {
    final hit = forceRefresh ? null : peek();
    onPeek?.call(hit != null);
    if (hit != null) return hit;
    return cache.lookup(
      kind: kind,
      key: key,
      sourceLanguage: params.sourceLanguage,
      targetLanguage: params.targetLanguage,
      forceRefresh: forceRefresh,
      loader: () => loader().timeout(timeout),
    );
  }
}

LookupAttempt<DictionaryResult> dictionaryAttempt(
  Ref ref,
  LookupDictionaryParams params, {
  bool refreshEmpty = false,
}) {
  final service = ref.read(dictionaryServiceProvider);
  return LookupAttempt(
    cache: ref.read(aiDictionaryCacheProvider),
    params: params,
    kind: AiKind.dictionary,
    key: lookupDictionaryCacheKey(params),
    loader: () => service.lookup(
      word: params.text,
      sourceLanguage: params.sourceLanguage,
      targetLanguage: params.targetLanguage,
      forceRefresh: refreshEmpty ? true : null,
    ),
  );
}

LookupAttempt<ContextualTranslationResult> contextualAttempt(
  Ref ref,
  LookupContextualParams params,
) {
  final service = ref.read(contextualTranslationServiceProvider);
  return LookupAttempt(
    cache: ref.read(aiContextualTranslationCacheProvider),
    params: params,
    kind: AiKind.contextualTranslation,
    key: lookupContextualTranslationCacheKey(params),
    loader: () => service.translate(
      text: params.text,
      sourceLanguage: params.sourceLanguage,
      targetLanguage: params.targetLanguage,
      context: params.context,
    ),
  );
}

Future<T> _translation<T extends Object>(
  Ref ref,
  LookupAttempt<T> attempt,
  String kind,
  bool forceRefresh,
) {
  return attempt.run(
    forceRefresh: forceRefresh,
    onPeek: (hit) => ref
        .read(analyticsProvider)
        .capture(
          AnalyticsEvents.translationRequested,
          properties: AnalyticsEvents.translationRequestedProps(
            kind: kind,
            cacheHit: hit,
          ),
        ),
  );
}

@Riverpod(retry: noProviderRetry)
Future<TranslationResult> lookupSheetTranslation(
  Ref ref,
  LookupTranslationParams params, {
  bool forceRefresh = false,
}) {
  final service = ref.read(translationServiceProvider);
  return _translation(
    ref,
    LookupAttempt(
      cache: ref.watch(aiTranslationCacheProvider),
      params: params,
      kind: AiKind.translation,
      key: lookupTranslationCacheKey(params),
      loader: () => service.translate(
        text: params.text,
        sourceLanguage: params.sourceLanguage,
        targetLanguage: params.targetLanguage,
      ),
    ),
    AnalyticsEvents.kindStandard,
    forceRefresh,
  );
}

@Riverpod(retry: noProviderRetry)
Future<ContextualTranslationResult> lookupSheetContextual(
  Ref ref,
  LookupContextualParams params, {
  bool forceRefresh = false,
}) {
  ref.watch(aiContextualTranslationCacheProvider);
  return _translation(
    ref,
    contextualAttempt(ref, params),
    AnalyticsEvents.kindContextual,
    forceRefresh,
  );
}

@Riverpod(retry: noProviderRetry)
Future<DictionaryResult> lookupSheetDictionary(
  Ref ref,
  LookupDictionaryParams params, {
  bool forceRefresh = false,
}) async {
  ref.watch(aiDictionaryCacheProvider);
  var cacheHit = false;
  final result = await dictionaryAttempt(
    ref,
    params,
  ).run(forceRefresh: forceRefresh, onPeek: (hit) => cacheHit = hit);
  if (ref.mounted) {
    ref
        .read(analyticsProvider)
        .capture(
          AnalyticsEvents.dictionaryLookupPerformed,
          properties: AnalyticsEvents.lookupPerformed(
            source: AnalyticsEvents.sourceSelection,
            cacheHit: cacheHit,
          ),
        );
  }
  return result;
}
