/// Pure BYOK configuration assembly for [ModalityProviderCard].
library;

import 'package:enjoy_player/features/ai/domain/ai_provider.dart';
import 'package:enjoy_player/features/ai/domain/ai_service_config.dart';
import 'package:enjoy_player/features/ai/domain/llm_api_spec.dart';
import 'package:enjoy_player/features/ai/domain/modality_byok_config.dart';
import 'package:enjoy_player/features/ai/domain/modality_kind.dart';
import 'package:enjoy_player/features/ai/domain/speech_byok_kind.dart';

AIServiceConfig buildModalityByokConfig({
  required ModalityKind modality,
  required LlmApiSpec apiSpec,
  required SpeechByokKind speechKind,
  required String baseUrl,
  required String model,
  required String region,
  required String? presetId,
}) {
  if (modality == ModalityKind.llm) {
    return AIServiceConfig(
      provider: AIProvider.byok,
      llmByok: LlmByokConfig(
        apiSpec: apiSpec,
        baseUrl: baseUrl.trim(),
        model: model.trim(),
        presetId: presetId,
      ),
    );
  }
  final useAzureSpeech =
      modality == ModalityKind.assessment ||
      speechKind == SpeechByokKind.azureSpeech;
  return AIServiceConfig(
    provider: AIProvider.byok,
    speechByok: useAzureSpeech
        ? SpeechByokConfig(
            kind: SpeechByokKind.azureSpeech,
            region: region.trim(),
          )
        : SpeechByokConfig(
            kind: SpeechByokKind.openAiCompatible,
            baseUrl: baseUrl.trim(),
            model: model.trim(),
          ),
  );
}
