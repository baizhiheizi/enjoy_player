import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:enjoy_player/data/api/api_client_provider.dart';
import 'package:enjoy_player/data/api/api_exception.dart';
import 'package:enjoy_player/data/api/byok_secret_store.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/ai/application/ai_modality_config_controller.dart';
import 'package:enjoy_player/features/ai/data/ai_modality_config_repository.dart';
import 'package:enjoy_player/features/ai/domain/ai_modality_configs.dart';
import 'package:enjoy_player/features/ai/domain/ai_provider.dart';
import 'package:enjoy_player/features/ai/domain/ai_service_config.dart';
import 'package:enjoy_player/features/ai/domain/byok_config_validator.dart';
import 'package:enjoy_player/features/ai/domain/llm_api_spec.dart';
import 'package:enjoy_player/features/ai/domain/modality_byok_config.dart';
import 'package:enjoy_player/features/ai/domain/modality_kind.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../../helpers/fake_byok_secret_store.dart';

void main() {
  test('controller starts with defaults when Drift key absent', () async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        aiModalityConfigRepositoryProvider.overrideWith(
          (ref) => AiModalityConfigRepository(
            db,
            FakeByokSecretStore(),
            const ByokConfigValidator(),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    expect(
      container.read(aiModalityConfigCtrlProvider),
      AiModalityConfigs.defaults,
    );

    await Future<void>.delayed(Duration.zero);
    expect(
      container.read(aiModalityConfigCtrlProvider),
      AiModalityConfigs.defaults,
    );
  });

  test('controller keeps assessment Enjoy when only LLM uses BYOK', () async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    final secrets = FakeByokSecretStore();

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        byokSecretStoreProvider.overrideWithValue(secrets),
        aiModalityConfigRepositoryProvider.overrideWith(
          (ref) => AiModalityConfigRepository(
            db,
            secrets,
            const ByokConfigValidator(),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    await Future<void>.delayed(Duration.zero);

    final result = await container
        .read(aiModalityConfigCtrlProvider.notifier)
        .saveModality(
          modality: ModalityKind.llm,
          config: const AIServiceConfig(
            provider: AIProvider.byok,
            llmByok: LlmByokConfig(
              apiSpec: LlmApiSpec.openAiCompatible,
              baseUrl: 'https://api.openai.com/v1',
              model: 'gpt-4o-mini',
            ),
          ),
          apiKey: 'sk-test',
        );
    expect(result.isValid, isTrue);

    final configs = container.read(aiModalityConfigCtrlProvider);
    expect(configs.llm.provider, AIProvider.byok);
    expect(configs.assessment.provider, AIProvider.enjoy);
    expect(configs.asr.provider, AIProvider.enjoy);
  });

  test('resets and rehydrates on account switch and sign-out', () async {
    final dbA = AppDatabase(executor: NativeDatabase.memory());
    final dbB = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(dbA.close);
    addTearDown(dbB.close);

    final secretsA = FakeByokSecretStore();
    final secretsB = FakeByokSecretStore();
    final repoA = AiModalityConfigRepository(
      dbA,
      secretsA,
      const ByokConfigValidator(),
    );
    final repoB = AiModalityConfigRepository(
      dbB,
      secretsB,
      const ByokConfigValidator(),
    );
    await repoA.saveModality(
      modality: ModalityKind.llm,
      config: const AIServiceConfig(
        provider: AIProvider.byok,
        llmByok: LlmByokConfig(
          apiSpec: LlmApiSpec.openAiCompatible,
          baseUrl: 'https://api.openai.com/v1',
          model: 'model-a',
        ),
      ),
      apiKey: 'sk-a',
    );

    final sessionCtrl = _MutableAccountSessionCtrl('user-a');
    final container = ProviderContainer(
      overrides: [
        accountSessionCtrlProvider.overrideWith(() => sessionCtrl),
        aiModalityConfigRepositoryProvider.overrideWith((ref) {
          final uid = ref.watch(
            accountSessionCtrlProvider.select((s) => s.userId),
          );
          return uid == 'user-a' ? repoA : repoB;
        }),
      ],
    );
    addTearDown(container.dispose);

    container.read(aiModalityConfigCtrlProvider);
    await Future<void>.delayed(Duration.zero);
    expect(
      container.read(aiModalityConfigCtrlProvider).llm.llmByok?.model,
      'model-a',
    );

    sessionCtrl.setUserId('user-b');
    expect(
      container.read(aiModalityConfigCtrlProvider),
      AiModalityConfigs.defaults,
    );
    await Future<void>.delayed(Duration.zero);
    expect(
      container.read(aiModalityConfigCtrlProvider),
      AiModalityConfigs.defaults,
    );

    sessionCtrl.setUserId('user-a');
    expect(
      container.read(aiModalityConfigCtrlProvider),
      AiModalityConfigs.defaults,
    );
    await Future<void>.delayed(Duration.zero);
    expect(
      container.read(aiModalityConfigCtrlProvider).llm.llmByok?.model,
      'model-a',
    );

    sessionCtrl.setUserId(null);
    expect(
      container.read(aiModalityConfigCtrlProvider),
      AiModalityConfigs.defaults,
    );
  });

  test('stale hydrate cannot overwrite concurrent saveModality', () async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    final secrets = FakeByokSecretStore();
    final hydrateGate = Completer<void>();
    final repo = _GatedLoadRepository(
      db,
      secrets,
      const ByokConfigValidator(),
      firstLoadGate: hydrateGate,
    );
    final sessionCtrl = _MutableAccountSessionCtrl('user-a');
    final container = ProviderContainer(
      overrides: [
        accountSessionCtrlProvider.overrideWith(() => sessionCtrl),
        aiModalityConfigRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);

    container.read(aiModalityConfigCtrlProvider);
    await Future<void>.delayed(Duration.zero);
    expect(repo.loadCalls, 1);

    final saveResult = await container
        .read(aiModalityConfigCtrlProvider.notifier)
        .saveModality(
          modality: ModalityKind.llm,
          config: const AIServiceConfig(
            provider: AIProvider.byok,
            llmByok: LlmByokConfig(
              apiSpec: LlmApiSpec.openAiCompatible,
              baseUrl: 'https://api.openai.com/v1',
              model: 'saved-model',
            ),
          ),
          apiKey: 'sk-saved',
        );
    expect(saveResult.isValid, isTrue);
    expect(
      container.read(aiModalityConfigCtrlProvider).llm.llmByok?.model,
      'saved-model',
    );

    hydrateGate.complete();
    await Future<void>.delayed(Duration.zero);
    expect(
      container.read(aiModalityConfigCtrlProvider).llm.llmByok?.model,
      'saved-model',
    );
  });

  test(
    'fetchModels resolves saved API key when apiKey input is empty',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final secrets = FakeByokSecretStore();
      String? seenAuthHeader;
      final mockClient = MockClient((request) async {
        seenAuthHeader = request.headers['Authorization'];
        return http.Response(
          jsonEncode({
            'data': [
              {'id': 'gpt-4o-mini'},
              {'id': 'gpt-4o'},
            ],
          }),
          200,
        );
      });

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          byokSecretStoreProvider.overrideWithValue(secrets),
          httpClientProvider.overrideWithValue(mockClient),
          aiModalityConfigRepositoryProvider.overrideWith(
            (ref) => AiModalityConfigRepository(
              db,
              secrets,
              const ByokConfigValidator(),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      final ctrl = container.read(aiModalityConfigCtrlProvider.notifier);
      await ctrl.saveModality(
        modality: ModalityKind.llm,
        config: const AIServiceConfig(
          provider: AIProvider.byok,
          llmByok: LlmByokConfig(
            apiSpec: LlmApiSpec.openAiCompatible,
            baseUrl: 'https://api.openai.com/v1',
            model: 'gpt-4o-mini',
          ),
        ),
        apiKey: 'sk-saved-secret',
      );

      final models = await ctrl.fetchModels(
        baseUrl: 'https://api.openai.com/v1',
        apiKey: '',
      );
      expect(seenAuthHeader, 'Bearer sk-saved-secret');
      expect(models, ['gpt-4o', 'gpt-4o-mini']);

      final connected = await ctrl.testConnection(
        modality: ModalityKind.llm,
        config: const AIServiceConfig(
          provider: AIProvider.byok,
          llmByok: LlmByokConfig(
            apiSpec: LlmApiSpec.openAiCompatible,
            baseUrl: 'https://api.openai.com/v1',
            model: 'gpt-4o-mini',
          ),
        ),
      );
      expect(connected, isTrue);
    },
  );

  test('blocks saved key reuse across provider/origin boundaries with zero HTTP calls', () async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    final secrets = FakeByokSecretStore();
    var httpCalls = 0;
    String? lastAuthHeader;
    final mockClient = MockClient((request) async {
      httpCalls++;
      lastAuthHeader = request.headers['Authorization'];
      return http.Response(
        jsonEncode({
          'data': [
            {'id': 'gpt-4o-mini'},
          ],
        }),
        200,
      );
    });

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        byokSecretStoreProvider.overrideWithValue(secrets),
        httpClientProvider.overrideWithValue(mockClient),
        aiModalityConfigRepositoryProvider.overrideWith(
          (ref) => AiModalityConfigRepository(
            db,
            secrets,
            const ByokConfigValidator(),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    final ctrl = container.read(aiModalityConfigCtrlProvider.notifier);
    final openAiSave = await ctrl.saveModality(
      modality: ModalityKind.llm,
      config: const AIServiceConfig(
        provider: AIProvider.byok,
        llmByok: LlmByokConfig(
          apiSpec: LlmApiSpec.openAiCompatible,
          baseUrl: 'https://api.openai.com/v1',
          model: 'gpt-4o-mini',
          presetId: 'openai',
        ),
      ),
      apiKey: 'sk-openai-secret',
    );
    expect(openAiSave.isValid, isTrue);

    const deepSeekConfig = AIServiceConfig(
      provider: AIProvider.byok,
      llmByok: LlmByokConfig(
        apiSpec: LlmApiSpec.openAiCompatible,
        baseUrl: 'https://api.deepseek.com/v1',
        model: 'deepseek-chat',
        presetId: 'deepseek',
      ),
    );

    await expectLater(
      () =>
          ctrl.fetchModels(baseUrl: 'https://api.deepseek.com/v1', apiKey: ''),
      throwsA(isA<ApiException>()),
    );
    await expectLater(
      () => ctrl.fetchModels(
        baseUrl: 'https://api.openai.com:8443/v1',
        apiKey: '',
      ),
      throwsA(isA<ApiException>()),
    );
    await expectLater(
      () => ctrl.fetchModels(
        baseUrl: 'https://api.openai.com/v1',
        apiKey: '',
        apiSpec: LlmApiSpec.anthropicCompatible,
      ),
      throwsA(isA<ApiException>()),
    );

    final deepSeekConnected = await ctrl.testConnection(
      modality: ModalityKind.llm,
      config: deepSeekConfig,
      apiKey: '',
    );
    expect(deepSeekConnected, isFalse);
    expect(httpCalls, 0);

    final deepSeekSave = await ctrl.saveModality(
      modality: ModalityKind.llm,
      config: deepSeekConfig,
      apiKey: null,
    );
    expect(deepSeekSave.isValid, isFalse);
    expect(deepSeekSave.errors, contains(ByokValidationError.apiKeyRequired));
    expect(httpCalls, 0);

    final sameOriginModels = await ctrl.fetchModels(
      baseUrl: 'HTTPS://API.OPENAI.COM/v1/',
      apiKey: '',
    );
    expect(sameOriginModels, ['gpt-4o-mini']);
    expect(lastAuthHeader, 'Bearer sk-openai-secret');
    expect(httpCalls, 1);

    final sameOriginSave = await ctrl.saveModality(
      modality: ModalityKind.llm,
      config: const AIServiceConfig(
        provider: AIProvider.byok,
        llmByok: LlmByokConfig(
          apiSpec: LlmApiSpec.openAiCompatible,
          baseUrl: 'HTTPS://API.OPENAI.COM/v1',
          model: 'gpt-4o',
          presetId: 'openai',
        ),
      ),
      apiKey: null,
    );
    expect(sameOriginSave.isValid, isTrue);
  });
}

class _MutableAccountSessionCtrl extends AccountSessionCtrl {
  _MutableAccountSessionCtrl(this._initial);
  final String? _initial;

  @override
  AccountSession build() => AccountSession(_initial);

  void setUserId(String? userId) {
    state = state.transition(userId);
  }
}

class _GatedLoadRepository extends AiModalityConfigRepository {
  _GatedLoadRepository(
    super.db,
    super.secrets,
    super.validator, {
    required this.firstLoadGate,
  });

  final Completer<void> firstLoadGate;
  int loadCalls = 0;

  @override
  Future<AiModalityConfigs> load() async {
    loadCalls++;
    if (loadCalls == 1) {
      await firstLoadGate.future;
      return AiModalityConfigs.defaults;
    }
    return super.load();
  }
}
