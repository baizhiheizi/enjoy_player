import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/data/api/api_client_provider.dart';
import 'package:enjoy_player/data/api/byok_secret_store.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/features/ai/application/ai_modality_config_controller.dart';
import 'package:enjoy_player/features/ai/domain/ai_modality_configs.dart';
import 'package:enjoy_player/features/ai/data/byok/byok_asr_azure_capability.dart';
import 'package:enjoy_player/features/ai/data/byok/byok_asr_openai_capability.dart';
import 'package:enjoy_player/features/ai/data/byok/byok_assessment_azure_capability.dart';
import 'package:enjoy_player/features/ai/data/byok/byok_dictionary_capability.dart';
import 'package:enjoy_player/features/ai/data/byok/byok_llm_capability.dart';
import 'package:enjoy_player/features/ai/data/byok/byok_tts_azure_capability.dart';
import 'package:enjoy_player/features/ai/data/byok/byok_tts_openai_capability.dart';
import 'package:enjoy_player/features/ai/data/byok/byok_translation_capability.dart';
import 'package:enjoy_player/features/ai/data/enjoy/enjoy_asr_capability.dart';
import 'package:enjoy_player/features/ai/data/enjoy/enjoy_assessment_capability.dart';
import 'package:enjoy_player/features/ai/data/enjoy/enjoy_contextual_translation_capability.dart';
import 'package:enjoy_player/features/ai/data/enjoy/enjoy_dictionary_capability.dart';
import 'package:enjoy_player/features/ai/data/enjoy/enjoy_llm_capability.dart';
import 'package:enjoy_player/features/ai/data/enjoy/enjoy_translation_capability.dart';
import 'package:enjoy_player/features/ai/data/enjoy/enjoy_tts_capability.dart';
import 'package:enjoy_player/features/ai/data/stub_ai_capabilities.dart';
import 'package:enjoy_player/features/ai/domain/ai_provider.dart';
import 'package:enjoy_player/features/ai/domain/ai_service_config.dart';
import 'package:enjoy_player/features/ai/domain/capabilities/asr_capability.dart';
import 'package:enjoy_player/features/ai/domain/capabilities/assessment_capability.dart';
import 'package:enjoy_player/features/ai/domain/capabilities/contextual_translation_capability.dart';
import 'package:enjoy_player/features/ai/domain/capabilities/dictionary_capability.dart';
import 'package:enjoy_player/features/ai/domain/capabilities/llm_capability.dart';
import 'package:enjoy_player/features/ai/domain/capabilities/translation_capability.dart';
import 'package:enjoy_player/features/ai/domain/capabilities/tts_capability.dart';
import 'package:enjoy_player/features/ai/domain/speech_byok_kind.dart';

part 'ai_capability_providers.g.dart';

AsrCapability resolveAsrCapability(Ref ref, AIServiceConfig config) {
  switch (config.provider) {
    case AIProvider.enjoy:
      return EnjoyAsrCapability(
        ref.watch(asrApiProvider),
        uploadApi: ref.watch(asrMediaUploadApiProvider),
      );
    case AIProvider.byok:
      final speechByok = config.speechByok;
      if (speechByok == null) return const ByokNotConfiguredAsrCapability();
      return switch (speechByok.kind) {
        SpeechByokKind.openAiCompatible => ByokAsrOpenAiCapability(
          config: speechByok,
          secrets: ref.watch(byokSecretStoreProvider),
          httpClient: ref.watch(httpClientProvider),
        ),
        SpeechByokKind.azureSpeech => ByokAsrAzureCapability(
          config: speechByok,
          secrets: ref.watch(byokSecretStoreProvider),
        ),
      };
  }
}

LlmCapability resolveLlmCapability(Ref ref, AIServiceConfig config) {
  switch (config.provider) {
    case AIProvider.enjoy:
      return EnjoyLlmCapability(ref.watch(chatApiProvider));
    case AIProvider.byok:
      final llmByok = config.llmByok;
      if (llmByok == null) return const ByokNotConfiguredLlmCapability();
      return ByokLlmCapability(llmByok, ref.watch(byokSecretStoreProvider));
  }
}

TranslationCapability resolveTranslationCapability(
  Ref ref,
  AIServiceConfig config,
) {
  switch (config.provider) {
    case AIProvider.enjoy:
      return EnjoyTranslationCapability(ref.watch(translationApiProvider));
    case AIProvider.byok:
      return ByokTranslationCapability(resolveLlmCapability(ref, config));
  }
}

DictionaryCapability resolveDictionaryCapability(
  Ref ref,
  AIServiceConfig config,
) {
  switch (config.provider) {
    case AIProvider.enjoy:
      return EnjoyDictionaryCapability(ref.watch(dictionaryApiProvider));
    case AIProvider.byok:
      return ByokDictionaryCapability(resolveLlmCapability(ref, config));
  }
}

ContextualTranslationCapability resolveContextualTranslationCapability(
  Ref ref,
  AIServiceConfig config,
) {
  switch (config.provider) {
    case AIProvider.enjoy:
      return EnjoyContextualTranslationCapability(
        ref.watch(llmCapabilityProvider),
      );
    case AIProvider.byok:
      return EnjoyContextualTranslationCapability(
        resolveLlmCapability(ref, config),
      );
  }
}

TtsCapability resolveTtsCapability(Ref ref, AIServiceConfig config) {
  switch (config.provider) {
    case AIProvider.enjoy:
      return EnjoyTtsCapability(tokenCache: ref.watch(azureTokenCacheProvider));
    case AIProvider.byok:
      final speechByok = config.speechByok;
      if (speechByok == null) return const ByokNotConfiguredTtsCapability();
      return switch (speechByok.kind) {
        SpeechByokKind.openAiCompatible => ByokTtsOpenAiCapability(
          config: speechByok,
          secrets: ref.watch(byokSecretStoreProvider),
          httpClient: ref.watch(httpClientProvider),
        ),
        SpeechByokKind.azureSpeech => ByokTtsAzureCapability(
          config: speechByok,
          secrets: ref.watch(byokSecretStoreProvider),
        ),
      };
  }
}

AssessmentCapability resolveAssessmentCapability(
  Ref ref,
  AIServiceConfig config,
) {
  switch (config.provider) {
    case AIProvider.enjoy:
      return EnjoyAssessmentCapability(
        tokenCache: ref.watch(azureTokenCacheProvider),
      );
    case AIProvider.byok:
      final speechByok = config.speechByok;
      if (speechByok == null) {
        return const ByokNotConfiguredAssessmentCapability();
      }
      return ByokAssessmentAzureCapability(
        config: speechByok,
        secrets: ref.watch(byokSecretStoreProvider),
      );
  }
}

@Riverpod(keepAlive: true)
AiModalityConfigs aiModalityConfigs(Ref ref) {
  return ref.watch(aiModalityConfigCtrlProvider);
}

@Riverpod(keepAlive: true)
AsrCapability asrCapability(Ref ref) {
  final c = ref.watch(aiModalityConfigsProvider.select((m) => m.asr));
  return resolveAsrCapability(ref, c);
}

@Riverpod(keepAlive: true)
LlmCapability llmCapability(Ref ref) {
  final c = ref.watch(aiModalityConfigsProvider.select((m) => m.llm));
  return resolveLlmCapability(ref, c);
}

@Riverpod(keepAlive: true)
TranslationCapability translationCapability(Ref ref) {
  final c = ref.watch(aiModalityConfigsProvider.select((m) => m.translation));
  return resolveTranslationCapability(ref, c);
}

@Riverpod(keepAlive: true)
DictionaryCapability dictionaryCapability(Ref ref) {
  final c = ref.watch(aiModalityConfigsProvider.select((m) => m.dictionary));
  return resolveDictionaryCapability(ref, c);
}

@Riverpod(keepAlive: true)
ContextualTranslationCapability contextualTranslationCapability(Ref ref) {
  final c = ref.watch(aiModalityConfigsProvider.select((m) => m.llm));
  return resolveContextualTranslationCapability(ref, c);
}

@Riverpod(keepAlive: true)
TtsCapability ttsCapability(Ref ref) {
  final c = ref.watch(aiModalityConfigsProvider.select((m) => m.tts));
  return resolveTtsCapability(ref, c);
}

@Riverpod(keepAlive: true)
AssessmentCapability assessmentCapability(Ref ref) {
  final c = ref.watch(aiModalityConfigsProvider.select((m) => m.assessment));
  return resolveAssessmentCapability(ref, c);
}
