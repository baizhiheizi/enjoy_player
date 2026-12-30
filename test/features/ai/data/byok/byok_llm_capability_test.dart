import 'dart:convert';

import 'package:ai_sdk_dart/ai_sdk_dart.dart' as ai_sdk;
import 'package:ai_sdk_provider/ai_sdk_provider.dart';
import 'package:enjoy_player/data/api/api_exception.dart';
import 'package:enjoy_player/features/ai/data/byok/byok_llm_capability.dart';
import 'package:enjoy_player/features/ai/data/byok/byok_llm_model_factory.dart';
import 'package:enjoy_player/features/ai/domain/chat_message.dart';
import 'package:enjoy_player/features/ai/domain/llm_api_spec.dart';
import 'package:enjoy_player/features/ai/domain/modality_byok_config.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/fake_byok_secret_store.dart';

ai_sdk.GenerateTextResult<Object?> _fakeResult(String text, {Object? output}) {
  return ai_sdk.GenerateTextResult<Object?>(
    text: text,
    output: output ?? text,
    content: const [],
    toolCalls: const [],
    toolResults: const [],
    toolApprovalRequests: const [],
    steps: const [],
    sources: const [],
    files: const [],
    reasoning: const [],
    reasoningText: '',
    requestMessages: const [],
    responseMessages: const [],
    request: const ai_sdk.GenerateTextRequest(system: null, messages: []),
    responseInfo: const ai_sdk.GenerateTextResponse(
      messages: [],
      body: null,
      metadata: null,
    ),
  );
}

final class _StubModel implements LanguageModelV3 {
  const _StubModel(this.provider, this.modelId);

  @override
  final String provider;

  @override
  final String modelId;

  @override
  String get specificationVersion => 'v3';

  @override
  Future<LanguageModelV3GenerateResult> doGenerate(
    LanguageModelV3CallOptions options,
  ) => throw UnimplementedError();

  @override
  Future<LanguageModelV3StreamResult> doStream(
    LanguageModelV3CallOptions options,
  ) => throw UnimplementedError();
}

void main() {
  final sampleKeyA = ['test', 'key', 'alpha'].join('-');
  final sampleKeyB = ['test', 'key', 'beta'].join('-');

  group('createByokLanguageModel', () {
    test('maps OpenAI-compatible config to openai provider', () {
      final model = createByokLanguageModel(
        config: const LlmByokConfig(
          apiSpec: LlmApiSpec.openAiCompatible,
          baseUrl: 'https://api.deepseek.com/v1/',
          model: 'deepseek-chat',
        ),
        apiKey: sampleKeyA,
      );
      expect(model.provider, 'openai');
      expect(model.modelId, 'deepseek-chat');
    });

    test('normalizes trailing slash on base URL', () {
      expect(
        normalizeByokBaseUrl('https://api.openai.com/v1/'),
        'https://api.openai.com/v1',
      );
    });

    test('rejects disallowed base URLs before constructing model', () {
      expect(
        () => createByokLanguageModel(
          config: const LlmByokConfig(
            apiSpec: LlmApiSpec.openAiCompatible,
            baseUrl: 'https://169.254.169.254/latest/meta-data',
            model: 'gpt-4o-mini',
          ),
          apiKey: sampleKeyA,
        ),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 400),
        ),
      );
      expect(
        () => createByokLanguageModel(
          config: const LlmByokConfig(
            apiSpec: LlmApiSpec.anthropicCompatible,
            baseUrl: 'https://[::ffff:127.0.0.1]/v1',
            model: 'claude-sonnet-4-20250514',
          ),
          apiKey: sampleKeyA,
        ),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 400),
        ),
      );
    });
  });

  group('ByokProviderCache', () {
    test(
      'reuses provider factory for matching (apiSpec, baseUrl, keyHash)',
      () {
        var builds = 0;
        final cache = ByokProviderCache(
          providerFactoryBuilder:
              ({
                required LlmApiSpec apiSpec,
                required String baseUrl,
                required String apiKey,
              }) {
                builds++;
                return (modelId) => _StubModel(apiSpec.name, modelId);
              },
        );

        const cfg = LlmByokConfig(
          apiSpec: LlmApiSpec.openAiCompatible,
          baseUrl: 'https://api.openai.com/v1/',
          model: 'gpt-4o-mini',
        );
        cache.getOrCreateModel(config: cfg, apiKey: sampleKeyA);
        cache.getOrCreateModel(config: cfg, apiKey: ' $sampleKeyA ');
        expect(builds, 1);
        expect(cache.length, 1);

        cache.getOrCreateModel(config: cfg, apiKey: sampleKeyB);
        expect(builds, 2);
        expect(cache.length, 2);
      },
    );
  });

  group('ByokLlmCapability', () {
    test(
      'generateText returns trimmed model output and caches provider',
      () async {
        var builds = 0;
        final cache = ByokProviderCache(
          providerFactoryBuilder:
              ({
                required LlmApiSpec apiSpec,
                required String baseUrl,
                required String apiKey,
              }) {
                builds++;
                return (modelId) => _StubModel(apiSpec.name, modelId);
              },
        );

        final capability = ByokLlmCapability(
          const LlmByokConfig(
            apiSpec: LlmApiSpec.openAiCompatible,
            baseUrl: 'https://api.openai.com/v1',
            model: 'gpt-4o-mini',
          ),
          FakeByokSecretStore.fixed(sampleKeyA),
          providerCache: cache,
          generateTextRunner:
              ({
                required LanguageModelV3 model,
                String? system,
                List<ai_sdk.ModelMessage>? messages,
                int? maxOutputTokens,
                double? temperature,
                ai_sdk.Output<Object?>? output,
                Duration? timeout,
              }) async {
                expect(model.modelId, 'gpt-4o-mini');
                expect(system, 'sys');
                expect(messages?.single.content, 'hello');
                expect(output, isNull);
                expect(timeout, isNotNull);
                return _fakeResult('  world  ');
              },
        );

        expect(
          await capability.generateText(
            systemPrompt: 'sys',
            userPrompt: 'hello',
          ),
          'world',
        );
        expect(
          await capability.generateText(
            systemPrompt: 'sys',
            userPrompt: 'hello',
          ),
          'world',
        );
        expect(builds, 1);
      },
    );

    test('generateChatCompletion forwards messages', () async {
      final capability = ByokLlmCapability(
        const LlmByokConfig(
          apiSpec: LlmApiSpec.anthropicCompatible,
          baseUrl: 'https://api.anthropic.com/v1',
          model: 'claude-sonnet-4-20250514',
        ),
        FakeByokSecretStore.fixed(sampleKeyA),
        generateTextRunner:
            ({
              required LanguageModelV3 model,
              String? system,
              List<ai_sdk.ModelMessage>? messages,
              int? maxOutputTokens,
              double? temperature,
              ai_sdk.Output<Object?>? output,
              Duration? timeout,
            }) async {
              expect(messages, hasLength(2));
              return _fakeResult('ok');
            },
      );

      final out = await capability.generateChatCompletion(
        messages: const [
          ChatMessage(role: ChatMessage.roleSystem, content: 's'),
          ChatMessage(role: ChatMessage.roleUser, content: 'u'),
        ],
      );
      expect(out, 'ok');
    });

    test(
      'maps json_object and json_schema responseFormat to ai_sdk Output',
      () async {
        final capturedOutputs = <ai_sdk.Output<Object?>?>[];
        final capability = ByokLlmCapability(
          const LlmByokConfig(
            apiSpec: LlmApiSpec.openAiCompatible,
            baseUrl: 'https://api.openai.com/v1',
            model: 'gpt-4o-mini',
          ),
          FakeByokSecretStore.fixed(sampleKeyA),
          generateTextRunner:
              ({
                required LanguageModelV3 model,
                String? system,
                List<ai_sdk.ModelMessage>? messages,
                int? maxOutputTokens,
                double? temperature,
                ai_sdk.Output<Object?>? output,
                Duration? timeout,
              }) async {
                capturedOutputs.add(output);
                return _fakeResult('', output: const {'ok': true});
              },
        );

        final jsonOut = await capability.generateChatCompletion(
          messages: const [
            ChatMessage(role: ChatMessage.roleUser, content: 'hi'),
          ],
          responseFormat: const {'type': 'json_object'},
        );
        expect(jsonDecode(jsonOut), {'ok': true});

        final schemaOut = await capability.generateChatCompletion(
          messages: const [
            ChatMessage(role: ChatMessage.roleUser, content: 'hi'),
          ],
          responseFormat: const {
            'type': 'json_schema',
            'json_schema': {
              'name': 'reply',
              'schema': {
                'type': 'object',
                'properties': {
                  'ok': {'type': 'boolean'},
                },
              },
            },
          },
        );
        expect(jsonDecode(schemaOut), {'ok': true});

        expect(capturedOutputs[0], isA<ai_sdk.JsonOutput>());
        expect(capturedOutputs[1], isA<ai_sdk.ObjectOutput<Object?>>());
      },
    );
  });
}
