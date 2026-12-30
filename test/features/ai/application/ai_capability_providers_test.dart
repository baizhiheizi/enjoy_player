import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/api_client_provider.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/data/api/services/ai/asr_api.dart';
import 'package:enjoy_player/data/api/services/ai/chat_api.dart';
import 'package:enjoy_player/features/ai/application/ai_capability_providers.dart';
import 'package:enjoy_player/features/ai/application/ai_modality_config_controller.dart';
import 'package:enjoy_player/features/ai/domain/ai_modality_configs.dart';
import 'package:enjoy_player/features/ai/data/byok/byok_asr_azure_capability.dart';
import 'package:enjoy_player/features/ai/data/byok/byok_asr_openai_capability.dart';
import 'package:enjoy_player/features/ai/data/enjoy/enjoy_asr_capability.dart';
import 'package:enjoy_player/features/ai/data/enjoy/enjoy_llm_capability.dart';
import 'package:enjoy_player/features/ai/domain/ai_provider.dart';
import 'package:enjoy_player/features/ai/domain/ai_service_config.dart';
import 'package:enjoy_player/features/ai/domain/modality_byok_config.dart';
import 'package:enjoy_player/features/ai/domain/speech_byok_kind.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

class _NullApiClient extends ApiClient {
  _NullApiClient()
    : super(
        httpClient: _NullHttpClient(),
        getBaseUrl: () async => 'https://test.invalid',
        getAccessToken: () async => null,
      );
}

class _NullHttpClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    throw UnsupportedError('Not used in capability routing test');
  }
}

void main() {
  test(
    'llmCapabilityProvider returns EnjoyLlmCapability for default config',
    () {
      final container = ProviderContainer(
        overrides: [
          aiModalityConfigsProvider.overrideWithValue(
            AiModalityConfigs.defaults,
          ),
          chatApiProvider.overrideWithValue(ChatApi(_NullApiClient())),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(llmCapabilityProvider), isA<EnjoyLlmCapability>());
    },
  );

  test('asrCapabilityProvider resolves Enjoy, OpenAI, and Azure paths', () {
    final api = AsrApi(_NullApiClient());
    final configs = <AIServiceConfig>[
      const AIServiceConfig(provider: AIProvider.enjoy),
      const AIServiceConfig(
        provider: AIProvider.byok,
        speechByok: SpeechByokConfig(
          kind: SpeechByokKind.openAiCompatible,
          baseUrl: 'https://example.invalid/v1',
          model: 'whisper-1',
        ),
      ),
      const AIServiceConfig(
        provider: AIProvider.byok,
        speechByok: SpeechByokConfig(
          kind: SpeechByokKind.azureSpeech,
          region: 'eastus',
        ),
      ),
    ];
    final expected = <Type>[
      EnjoyAsrCapability,
      ByokAsrOpenAiCapability,
      ByokAsrAzureCapability,
    ];

    for (var i = 0; i < configs.length; i++) {
      final container = ProviderContainer(
        overrides: [
          aiModalityConfigsProvider.overrideWithValue(
            AiModalityConfigs(
              asr: configs[i],
              tts: AiModalityConfigs.defaults.tts,
              llm: AiModalityConfigs.defaults.llm,
              translation: AiModalityConfigs.defaults.translation,
              dictionary: AiModalityConfigs.defaults.dictionary,
              assessment: AiModalityConfigs.defaults.assessment,
            ),
          ),
          asrApiProvider.overrideWithValue(api),
        ],
      );
      addTearDown(container.dispose);
      expect(container.read(asrCapabilityProvider).runtimeType, expected[i]);
    }
  });

  test(
    'changing one modality rebuilds only that modality capability',
    () async {
      final api = _NullApiClient();
      final container = ProviderContainer(
        overrides: [
          aiModalityConfigCtrlProvider.overrideWith(
            _MutableModalityConfigs.new,
          ),
          aiApiClientProvider.overrideWithValue(api),
        ],
      );
      addTearDown(container.dispose);

      var asrRuns = 0;
      var llmRuns = 0;
      var translationRuns = 0;
      var dictionaryRuns = 0;
      var contextualRuns = 0;
      var ttsRuns = 0;
      var assessmentRuns = 0;

      container.listen(asrCapabilityProvider, (_, _) => asrRuns++);
      container.listen(llmCapabilityProvider, (_, _) => llmRuns++);
      container.listen(
        translationCapabilityProvider,
        (_, _) => translationRuns++,
      );
      container.listen(
        dictionaryCapabilityProvider,
        (_, _) => dictionaryRuns++,
      );
      container.listen(
        contextualTranslationCapabilityProvider,
        (_, _) => contextualRuns++,
      );
      container.listen(ttsCapabilityProvider, (_, _) => ttsRuns++);
      container.listen(
        assessmentCapabilityProvider,
        (_, _) => assessmentRuns++,
      );

      final ctrl =
          container.read(aiModalityConfigCtrlProvider.notifier)
              as _MutableModalityConfigs;
      ctrl.setState(
        AiModalityConfigs(
          asr: const AIServiceConfig(
            provider: AIProvider.byok,
            speechByok: SpeechByokConfig(
              kind: SpeechByokKind.openAiCompatible,
              baseUrl: 'https://example.invalid/v1',
              model: 'whisper-1',
            ),
          ),
          tts: AiModalityConfigs.defaults.tts,
          llm: AiModalityConfigs.defaults.llm,
          translation: AiModalityConfigs.defaults.translation,
          dictionary: AiModalityConfigs.defaults.dictionary,
          assessment: AiModalityConfigs.defaults.assessment,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(asrRuns, 1);
      expect(llmRuns, 0);
      expect(translationRuns, 0);
      expect(dictionaryRuns, 0);
      expect(contextualRuns, 0);
      expect(ttsRuns, 0);
      expect(assessmentRuns, 0);
    },
  );

  test('Enjoy capabilities rebuild when aiApiClientProvider changes', () async {
    final clientProvider = NotifierProvider<_ClientHolder, _NullApiClient>(
      _ClientHolder.new,
    );
    final container = ProviderContainer(
      overrides: [
        aiModalityConfigsProvider.overrideWithValue(AiModalityConfigs.defaults),
        aiApiClientProvider.overrideWith((ref) => ref.watch(clientProvider)),
      ],
    );
    addTearDown(container.dispose);

    var asrRuns = 0;
    var llmRuns = 0;
    var translationRuns = 0;
    var dictionaryRuns = 0;
    var contextualRuns = 0;
    var ttsRuns = 0;
    var assessmentRuns = 0;

    container.listen(asrCapabilityProvider, (_, _) => asrRuns++);
    container.listen(llmCapabilityProvider, (_, _) => llmRuns++);
    container.listen(
      translationCapabilityProvider,
      (_, _) => translationRuns++,
    );
    container.listen(dictionaryCapabilityProvider, (_, _) => dictionaryRuns++);
    container.listen(
      contextualTranslationCapabilityProvider,
      (_, _) => contextualRuns++,
    );
    container.listen(ttsCapabilityProvider, (_, _) => ttsRuns++);
    container.listen(assessmentCapabilityProvider, (_, _) => assessmentRuns++);

    final initialAsr = container.read(asrCapabilityProvider);
    final initialLlm = container.read(llmCapabilityProvider);
    final initialTranslation = container.read(translationCapabilityProvider);
    final initialDictionary = container.read(dictionaryCapabilityProvider);
    final initialContextual = container.read(
      contextualTranslationCapabilityProvider,
    );
    final initialTts = container.read(ttsCapabilityProvider);
    final initialAssessment = container.read(assessmentCapabilityProvider);

    container.read(clientProvider.notifier).replace(_NullApiClient());
    await Future<void>.delayed(Duration.zero);

    expect(asrRuns, 1);
    expect(llmRuns, 1);
    expect(translationRuns, 1);
    expect(dictionaryRuns, 1);
    expect(contextualRuns, 1);
    expect(ttsRuns, 1);
    expect(assessmentRuns, 1);

    expect(
      identical(container.read(asrCapabilityProvider), initialAsr),
      isFalse,
    );
    expect(
      identical(container.read(llmCapabilityProvider), initialLlm),
      isFalse,
    );
    expect(
      identical(
        container.read(translationCapabilityProvider),
        initialTranslation,
      ),
      isFalse,
    );
    expect(
      identical(
        container.read(dictionaryCapabilityProvider),
        initialDictionary,
      ),
      isFalse,
    );
    expect(
      identical(
        container.read(contextualTranslationCapabilityProvider),
        initialContextual,
      ),
      isFalse,
    );
    expect(
      identical(container.read(ttsCapabilityProvider), initialTts),
      isFalse,
    );
    expect(
      identical(
        container.read(assessmentCapabilityProvider),
        initialAssessment,
      ),
      isFalse,
    );
  });
}

class _ClientHolder extends Notifier<_NullApiClient> {
  @override
  _NullApiClient build() => _NullApiClient();

  void replace(_NullApiClient next) {
    state = next;
  }
}

class _MutableModalityConfigs extends AiModalityConfigCtrl {
  @override
  AiModalityConfigs build() => AiModalityConfigs.defaults;

  void setState(AiModalityConfigs next) {
    state = next;
  }
}
