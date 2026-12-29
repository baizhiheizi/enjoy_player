import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/api_providers.dart';
import 'package:enjoy_player/data/api/services/speech_dna_api.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/speech_dna/application/speech_dna_providers.dart';
import 'package:enjoy_player/features/speech_dna/domain/speech_dna_models.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _SignedInAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(
    profile: UserProfile(
      id: 'u1',
      email: 'a@b.com',
      name: 'Reader',
      learningLanguage: 'en-US',
    ),
  );
}

class _SignedOutAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedOut();
}

class _PrefsCtrl extends AppPreferencesCtrl {
  @override
  Future<AppPreferencesState> build() async => AppPreferencesState.initial;
}

class _RecordingSpeechDnaApi extends SpeechDnaApi {
  _RecordingSpeechDnaApi()
    : super(
        ApiClient(
          httpClient: MockClient((_) async => http.Response('{}', 200)),
          getBaseUrl: () async => 'https://enjoy.bot',
          getAccessToken: () async => 'tok',
        ),
      );

  List<JsonMap>? lastDrillsPatch;
  String? lastPatchedRoundId;
  String? lastStatusPatch;
  num? lastRetestScorePatch;
  int updateCalls = 0;

  @override
  Future<JsonMap> overview({String language = 'en-US'}) async => {
    'status': 'ready',
    'language': language,
    'focus': {'phoneme': 'θ', 'sampleCount': 12},
  };

  @override
  Future<JsonMap> createRound({String language = 'en-US'}) async => {
    'id': 'r-created',
    'language': language,
    'targetPhoneme': 'θ',
    'status': 'in_progress',
    'drillsJson': [
      {'index': 4, 'sentence': 'Think first.', 'completed': false},
      {'index': 7, 'sentence': 'Three days.', 'completed': false},
    ],
  };

  @override
  Future<JsonMap> updateRound(
    String id, {
    List<JsonMap>? drillsJson,
    num? retestScore,
    String? retestRecordingId,
    String? status,
  }) async {
    updateCalls++;
    lastPatchedRoundId = id;
    lastDrillsPatch = drillsJson;
    lastRetestScorePatch = retestScore;
    lastStatusPatch = status;
    return {
      'id': id,
      'targetPhoneme': 'θ',
      'status': status ?? 'in_progress',
      'retestScore': retestScore,
      'drillsJson': drillsJson ?? [],
    };
  }
}

void main() {
  test('overview provider returns null when signed out', () async {
    final api = _RecordingSpeechDnaApi();
    final container = ProviderContainer(
      overrides: [
        authCtrlProvider.overrideWith(_SignedOutAuthCtrl.new),
        appPreferencesCtrlProvider.overrideWith(_PrefsCtrl.new),
        speechDnaApiProvider.overrideWithValue(api),
      ],
    );
    addTearDown(container.dispose);

    final result = await container.read(speechDnaOverviewProvider.future);
    expect(result, isNull);
  });

  test(
    'toggleDrill preserves index on every drill item and guards completed rounds',
    () async {
      final api = _RecordingSpeechDnaApi();
      final saved = <String>[];
      final container = ProviderContainer(
        overrides: [
          authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
          appPreferencesCtrlProvider.overrideWith(_PrefsCtrl.new),
          speechDnaApiProvider.overrideWithValue(api),
          speechDnaCraftSaverProvider.overrideWithValue((sentence) async {
            saved.add(sentence);
            return true;
          }),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final notifier = container.read(speechDnaControllerProvider.notifier);

      final created = await notifier.startRound();
      expect(created?.id, 'r-created');
      expect(saved, isEmpty);

      await notifier.toggleDrill(created!, created.drills.first, score: 85);
      expect(api.lastPatchedRoundId, 'r-created');
      expect(api.lastDrillsPatch, [
        {'index': 4, 'completed': true, 'score': 85.0},
        {'index': 7, 'completed': false},
      ]);

      final completed = await notifier.completeRetest(created, retestScore: 88);
      expect(api.lastStatusPatch, 'completed');
      expect(api.lastRetestScorePatch, 88);
      expect(completed?.isCompleted, isTrue);

      final callsBeforeGuard = api.updateCalls;
      final ignored = await notifier.completeRetest(
        completed!,
        retestScore: 95,
      );
      final ignoredDrill = await notifier.toggleDrill(
        completed,
        const SpeechDnaDrill(index: 4, sentence: 'Think first.'),
      );
      expect(ignored, isNull);
      expect(ignoredDrill, isNull);
      expect(api.updateCalls, callsBeforeGuard);

      final ok = await notifier.saveToCraft('Think clearly.');
      expect(ok, isTrue);
      expect(saved, ['Think clearly.']);
      expect(
        container.read(speechDnaControllerProvider).savedCraftSentences,
        contains('Think clearly.'),
      );
    },
  );
}
