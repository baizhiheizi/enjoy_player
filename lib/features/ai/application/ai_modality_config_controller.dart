import 'dart:async';

import 'package:enjoy_player/core/validation/byok_secret_mask.dart';
import 'package:enjoy_player/data/api/api_client_provider.dart';
import 'package:enjoy_player/data/api/byok_secret_store.dart';
import 'package:enjoy_player/data/api/http_resilience.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/ai/data/ai_modality_config_repository.dart';
import 'package:enjoy_player/features/ai/data/byok/byok_http_client.dart';
import 'package:enjoy_player/features/ai/data/byok/byok_openai_models.dart';
import 'package:enjoy_player/features/ai/domain/ai_modality_configs.dart';
import 'package:enjoy_player/features/ai/domain/ai_provider.dart';
import 'package:enjoy_player/features/ai/domain/ai_service_config.dart';
import 'package:enjoy_player/features/ai/domain/byok_config_validator.dart';
import 'package:enjoy_player/features/ai/domain/llm_api_spec.dart';
import 'package:enjoy_player/features/ai/domain/modality_kind.dart';
import 'package:enjoy_player/features/ai/domain/speech_byok_kind.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'ai_modality_config_controller.g.dart';

final RegExp _azureRegionPattern = RegExp(r'^[a-z0-9-]+$');

@Riverpod(keepAlive: true)
AiModalityConfigRepository aiModalityConfigRepository(Ref ref) {
  return AiModalityConfigRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(byokSecretStoreProvider),
    const ByokConfigValidator(),
  );
}

@Riverpod(keepAlive: true)
class AiModalityConfigCtrl extends _$AiModalityConfigCtrl {
  int _buildEpoch = 0;
  int _writeGen = 0;

  @override
  AiModalityConfigs build() {
    final userId = ref.watch(
      accountSessionCtrlProvider.select((s) => s.userId),
    );
    final buildEpoch = ++_buildEpoch;
    final writeGen = ++_writeGen;
    if (userId == null) {
      return AiModalityConfigs.defaults;
    }
    final repo = ref.watch(aiModalityConfigRepositoryProvider);
    unawaited(
      Future<void>.microtask(() => _hydrate(repo, buildEpoch, writeGen)),
    );
    return AiModalityConfigs.defaults;
  }

  Future<void> _hydrate(
    AiModalityConfigRepository repo,
    int buildEpoch,
    int writeGen,
  ) async {
    final loaded = await repo.load();
    if (!ref.mounted || _buildEpoch != buildEpoch || _writeGen != writeGen) {
      return;
    }
    state = loaded;
  }

  Future<ByokValidationResult> saveModality({
    required ModalityKind modality,
    required AIServiceConfig config,
    String? apiKey,
  }) async {
    final buildEpoch = _buildEpoch;
    final repo = ref.read(aiModalityConfigRepositoryProvider);
    final result = await repo.saveModality(
      modality: modality,
      config: config,
      apiKey: apiKey,
    );
    if (!result.isValid || !ref.mounted || _buildEpoch != buildEpoch) {
      return result;
    }
    final writeGen = ++_writeGen;
    final loaded = await repo.load();
    if (ref.mounted && _buildEpoch == buildEpoch && _writeGen == writeGen) {
      state = loaded;
    }
    return result;
  }

  Future<void> removeByok(ModalityKind modality) async {
    final buildEpoch = _buildEpoch;
    final repo = ref.read(aiModalityConfigRepositoryProvider);
    await repo.removeByok(modality);
    if (!ref.mounted || _buildEpoch != buildEpoch) return;
    final writeGen = ++_writeGen;
    final loaded = await repo.load();
    if (ref.mounted && _buildEpoch == buildEpoch && _writeGen == writeGen) {
      state = loaded;
    }
  }

  Future<void> setEnjoy(ModalityKind modality) async {
    await saveModality(
      modality: modality,
      config: const AIServiceConfig(provider: AIProvider.enjoy),
    );
  }

  Future<({bool hasKey, String? maskedPreview})> loadKeyHint(
    ModalityKind modality,
  ) async {
    final repo = ref.read(aiModalityConfigRepositoryProvider);
    final hasKey = await repo.hasApiKey(modality);
    String? preview;
    if (hasKey) {
      final key = await repo.readApiKey(modality);
      if (key != null && key.isNotEmpty) {
        preview = maskByokApiKey(key);
      }
    }
    return (hasKey: hasKey, maskedPreview: preview);
  }

  Future<String> _resolveApiKey({
    required ModalityKind modality,
    required String apiKey,
  }) async {
    final trimmed = apiKey.trim();
    if (trimmed.isNotEmpty) return trimmed;
    final saved = await ref
        .read(aiModalityConfigRepositoryProvider)
        .readApiKey(modality);
    return saved?.trim() ?? '';
  }

  Future<List<String>> fetchModels({
    required String baseUrl,
    required String apiKey,
    ModalityKind modality = ModalityKind.llm,
  }) async {
    final resolvedKey = await _resolveApiKey(
      modality: modality,
      apiKey: apiKey,
    );
    return fetchOpenAiCompatibleModels(
      baseUrl: baseUrl,
      apiKey: resolvedKey,
      client: ref.read(httpClientProvider),
    );
  }

  /// Probes the configured BYOK endpoint using the typed or saved API key.
  Future<bool> testConnection({
    required ModalityKind modality,
    required AIServiceConfig config,
    String apiKey = '',
  }) async {
    final resolvedKey = await _resolveApiKey(
      modality: modality,
      apiKey: apiKey,
    );
    if (resolvedKey.isEmpty) return false;
    final client = ref.read(httpClientProvider);

    if (modality == ModalityKind.llm) {
      final llm = config.llmByok;
      if (llm == null) return false;
      final uri = guardByokBaseUrl(
        baseUrl: llm.baseUrl,
        path: 'models',
        purpose: 'connection test',
      );
      final headers = switch (llm.apiSpec) {
        LlmApiSpec.openAiCompatible => byokBearerHeaders(apiKey: resolvedKey),
        LlmApiSpec.anthropicCompatible => {
          'x-api-key': resolvedKey,
          'anthropic-version': '2023-06-01',
          'Accept': 'application/json',
        },
        LlmApiSpec.googleCompatible => {
          'x-goog-api-key': resolvedKey,
          'Accept': 'application/json',
        },
      };
      final response = await client
          .get(uri, headers: headers)
          .timeout(kRestRequestTimeout);
      return response.statusCode >= 200 && response.statusCode < 300;
    }

    final speech = config.speechByok;
    if (speech == null) return false;
    if (speech.kind == SpeechByokKind.azureSpeech) {
      final region = (speech.region ?? '').trim().toLowerCase();
      if (!_azureRegionPattern.hasMatch(region)) return false;
      final uri = Uri.https(
        '$region.api.cognitive.microsoft.com',
        '/sts/v1.0/issueToken',
      );
      final response = await client
          .post(
            uri,
            headers: {
              'Ocp-Apim-Subscription-Key': resolvedKey,
              'Content-Length': '0',
            },
          )
          .timeout(kRestRequestTimeout);
      return response.statusCode >= 200 && response.statusCode < 300;
    }

    final baseUrl = speech.baseUrl ?? '';
    final uri = guardByokBaseUrl(
      baseUrl: baseUrl,
      path: 'models',
      purpose: 'connection test',
    );
    final response = await client
        .get(uri, headers: byokBearerHeaders(apiKey: resolvedKey))
        .timeout(kRestRequestTimeout);
    return response.statusCode >= 200 && response.statusCode < 300;
  }
}
