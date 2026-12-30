import 'dart:convert';

import 'package:ai_sdk_anthropic/ai_sdk_anthropic.dart';
import 'package:ai_sdk_google/ai_sdk_google.dart';
import 'package:ai_sdk_openai/ai_sdk_openai.dart';
import 'package:ai_sdk_provider/ai_sdk_provider.dart';
import 'package:crypto/crypto.dart';

import 'package:enjoy_player/core/cache/lru_store.dart';
import 'package:enjoy_player/features/ai/data/byok/byok_http_client.dart';
import 'package:enjoy_player/features/ai/domain/llm_api_spec.dart';
import 'package:enjoy_player/features/ai/domain/modality_byok_config.dart';

export 'package:enjoy_player/core/validation/byok_http.dart'
    show normalizeByokBaseUrl;

typedef ByokProviderCacheKey = (
  LlmApiSpec apiSpec,
  String baseUrl,
  String apiKeyHash,
);

typedef ByokModelFactory = LanguageModelV3 Function(String modelId);

typedef ByokProviderFactoryBuilder =
    ByokModelFactory Function({
      required LlmApiSpec apiSpec,
      required String baseUrl,
      required String apiKey,
    });

/// Returns a stable SHA-256 digest so plaintext API keys never sit in cache keys.
String hashByokApiKey(String apiKey) =>
    sha256.convert(utf8.encode(apiKey.trim())).toString();

ByokModelFactory _defaultProviderFactory({
  required LlmApiSpec apiSpec,
  required String baseUrl,
  required String apiKey,
}) => switch (apiSpec) {
  LlmApiSpec.openAiCompatible => OpenAIProvider(
    apiKey: apiKey,
    baseUrl: baseUrl,
  ).call,
  LlmApiSpec.anthropicCompatible => AnthropicProvider(
    apiKey: apiKey,
    baseUrl: baseUrl,
  ).call,
  LlmApiSpec.googleCompatible => GoogleGenerativeAIProvider(
    apiKey: apiKey,
    baseUrl: baseUrl,
  ).call,
};

/// Bounded cache of `ai_sdk_*` provider factories keyed by `(apiSpec, baseUrl, apiKeyHash)`.
///
/// Note: `ai_sdk_{openai,anthropic,google} 1.2.0` do not yet accept an injected
/// `Dio` instance and allocate one per call internally; caching the provider
/// factory avoids repeated reconstruction and preserves the cache seam.
final class ByokProviderCache {
  ByokProviderCache({
    int maxEntries = 8,
    ByokProviderFactoryBuilder? providerFactoryBuilder,
  }) : _entries = L1Store<ByokProviderCacheKey, ByokModelFactory>(
         capacity: maxEntries,
       ),
       _buildFactory = providerFactoryBuilder ?? _defaultProviderFactory;

  final L1Store<ByokProviderCacheKey, ByokModelFactory> _entries;
  final ByokProviderFactoryBuilder _buildFactory;

  int get length => _entries.size;

  LanguageModelV3 getOrCreateModel({
    required LlmByokConfig config,
    required String apiKey,
  }) {
    final trimmedKey = apiKey.trim();
    final baseUrl = guardByokBaseUrl(
      baseUrl: config.baseUrl,
      path: '',
      purpose: 'BYOK LLM (${config.apiSpec.name})',
    ).toString();
    final key = (config.apiSpec, baseUrl, hashByokApiKey(trimmedKey));
    final cached = _entries.peek(key);
    if (cached != null) {
      return cached(config.model);
    }
    final factory = _buildFactory(
      apiSpec: config.apiSpec,
      baseUrl: baseUrl,
      apiKey: trimmedKey,
    );
    _entries.put(key, factory);
    return factory(config.model);
  }
}

/// Builds a [LanguageModelV3] for BYOK LLM calls from persisted config + key.
LanguageModelV3 createByokLanguageModel({
  required LlmByokConfig config,
  required String apiKey,
}) {
  final trimmedKey = apiKey.trim();
  final baseUrl = guardByokBaseUrl(
    baseUrl: config.baseUrl,
    path: '',
    purpose: 'BYOK LLM (${config.apiSpec.name})',
  ).toString();
  return _defaultProviderFactory(
    apiSpec: config.apiSpec,
    baseUrl: baseUrl,
    apiKey: trimmedKey,
  )(config.model);
}
