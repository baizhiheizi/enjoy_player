/// Async data for dictionary lookup sheet sections (cached by Riverpod family
/// and the shared `AiResultCache` hierarchy — see issue #311).
library;

import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/cache/lru_store.dart';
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

@riverpod
Future<TranslationResult> lookupSheetTranslation(
  Ref ref,
  LookupTranslationParams params, {
  bool forceRefresh = false,
}) async {
  final cache = ref.read(aiTranslationCacheProvider);
  final key = lookupTranslationCacheKey(params);
  final l1Hit = !forceRefresh
      ? cache.peek(kind: AiKind.translation, key: key)
      : null;
  ref
      .read(analyticsProvider)
      .capture(
        AnalyticsEvents.translationRequested,
        properties: AnalyticsEvents.translationRequestedProps(
          kind: AnalyticsEvents.kindStandard,
          cacheHit: l1Hit != null,
        ),
      );
  if (l1Hit != null) return l1Hit;
  return cache.lookup(
    kind: AiKind.translation,
    key: key,
    sourceLanguage: params.sourceLanguage,
    targetLanguage: params.targetLanguage,
    loader: () => ref
        .read(translationServiceProvider)
        .translate(
          text: params.text,
          sourceLanguage: params.sourceLanguage,
          targetLanguage: params.targetLanguage,
        ),
    forceRefresh: forceRefresh,
  );
}

@riverpod
Future<DictionaryResult> lookupSheetDictionary(
  Ref ref,
  LookupDictionaryParams params, {
  bool forceRefresh = false,
}) async {
  final cache = ref.read(aiDictionaryCacheProvider);
  final key = lookupDictionaryCacheKey(params);
  final l1Hit = !forceRefresh
      ? cache.peek(kind: AiKind.dictionary, key: key)
      : null;
  final result =
      l1Hit ??
      await cache.lookup(
        kind: AiKind.dictionary,
        key: key,
        sourceLanguage: params.sourceLanguage,
        targetLanguage: params.targetLanguage,
        loader: () => ref
            .read(dictionaryServiceProvider)
            .lookup(
              word: params.text,
              sourceLanguage: params.sourceLanguage,
              targetLanguage: params.targetLanguage,
            ),
        forceRefresh: forceRefresh,
      );
  ref
      .read(analyticsProvider)
      .capture(
        AnalyticsEvents.dictionaryLookupPerformed,
        properties: AnalyticsEvents.lookupPerformed(
          source: AnalyticsEvents.sourceSelection,
          cacheHit: l1Hit != null,
        ),
      );
  return result;
}
