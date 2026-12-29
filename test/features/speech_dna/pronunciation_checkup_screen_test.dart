import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/api_providers.dart';
import 'package:enjoy_player/data/api/services/speech_dna_api.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/speech_dna/application/speech_dna_providers.dart';
import 'package:enjoy_player/features/speech_dna/domain/speech_dna_models.dart';
import 'package:enjoy_player/features/speech_dna/presentation/pronunciation_checkup_screen.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';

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

class _PrefsCtrl extends AppPreferencesCtrl {
  @override
  Future<AppPreferencesState> build() async => AppPreferencesState.initial;
}

class _StubSpeechDnaApi extends SpeechDnaApi {
  _StubSpeechDnaApi()
    : super(
        ApiClient(
          httpClient: MockClient((_) async => http.Response('{}', 200)),
          getBaseUrl: () async => 'https://enjoy.bot',
          getAccessToken: () async => 'tok',
        ),
      );

  List<JsonMap>? patchedDrills;

  @override
  Future<JsonMap> updateRound(
    String id, {
    List<JsonMap>? drillsJson,
    num? retestScore,
    String? retestRecordingId,
    String? status,
  }) async {
    patchedDrills = drillsJson;
    return {
      'id': id,
      'targetPhoneme': 'θ',
      'status': status ?? 'in_progress',
      'retestScore': retestScore,
      'retestSentence': 'Both paths lead north.',
      'drillsJson': [
        for (final item in (drillsJson ?? const <JsonMap>[]))
          {
            'index': item['index'],
            'sentence': 'Think through it.',
            'targetWords': ['Think'],
            'tip': 'Keep air flowing.',
            'completed': item['completed'],
            'score': item['score'],
          },
      ],
    };
  }
}

Widget _harness(Widget child, {List<Override> overrides = const []}) {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
  final router = GoRouter(
    initialLocation: kPronunciationRoutePath,
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const Scaffold(body: Text('home')),
      ),
      GoRoute(path: kPronunciationRoutePath, builder: (_, _) => child),
    ],
  );
  return ProviderScope(
    overrides: [
      authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
      appPreferencesCtrlProvider.overrideWith(_PrefsCtrl.new),
      ...overrides,
    ],
    child: MaterialApp.router(
      routerConfig: router,
      theme: ThemeData(
        colorScheme: scheme,
        useMaterial3: true,
        extensions: [EnjoyThemeTokens.build(scheme)],
      ),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    ),
  );
}

void main() {
  testWidgets('renders calm insufficient sample view without lock clutter', (
    tester,
  ) async {
    await tester.pumpWidget(
      _harness(
        const PronunciationCheckupScreen(),
        overrides: [
          speechDnaOverviewProvider.overrideWith(
            (ref) async => const SpeechDnaOverview(
              status: SpeechDnaStatus.insufficientSample,
              language: 'en-US',
              currentSamples: 4,
              requiredSamples: 10,
            ),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('speech-dna-insufficient-view')),
      findsOneWidget,
    );
    expect(find.text('4 of 10 samples'), findsOneWidget);
  });

  testWidgets(
    'renders drills, patches preserving index, and saves to Craft only on tap',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final api = _StubSpeechDnaApi();
      final saved = <String>[];

      final overview = SpeechDnaOverview(
        status: SpeechDnaStatus.ready,
        language: 'en-US',
        currentSamples: 12,
        requiredSamples: 10,
        focus: const SpeechDnaFocus(
          phoneme: 'θ',
          ipaHint: 'Place tongue lightly between teeth.',
          ewmaScore: 63,
          sampleCount: 8,
          weakWords: [
            SpeechDnaWeakWord(
              word: 'think',
              ipa: '/θɪŋk/',
              score: 58,
              recordingUrl: 'https://example.com/think.wav',
            ),
          ],
        ),
        activeRound: const SpeechDnaRound(
          id: 'round-1',
          targetPhoneme: 'θ',
          status: SpeechDnaRoundStatus.inProgress,
          baselineScore: 58,
          drills: [
            SpeechDnaDrill(
              index: 10,
              sentence: 'Think through it.',
              targetWords: ['Think'],
              tip: 'Keep air flowing.',
            ),
            SpeechDnaDrill(
              index: 20,
              sentence: 'Three thin paths.',
              targetWords: ['Three'],
            ),
            SpeechDnaDrill(
              index: 30,
              sentence: 'Thanks for everything.',
              targetWords: ['Thanks'],
            ),
          ],
          retestSentence: 'Both paths lead north.',
        ),
        history: [
          SpeechDnaRound(
            id: 'h1',
            targetPhoneme: 'θ',
            status: SpeechDnaRoundStatus.completed,
            baselineScore: 55,
            retestScore: 72,
            delta: 17,
            baselineRecordingUrl: 'https://example.com/b.wav',
            retestRecordingUrl: 'https://example.com/a.wav',
            retestSentence: 'Earth turns smoothly.',
            completedAt: DateTime.utc(2026, 12, 20),
          ),
        ],
      );

      await tester.pumpWidget(
        _harness(
          const PronunciationCheckupScreen(),
          overrides: [
            speechDnaApiProvider.overrideWithValue(api),
            speechDnaOverviewProvider.overrideWith((ref) async => overview),
            speechDnaCraftSaverProvider.overrideWithValue((sentence) async {
              saved.add(sentence);
              return true;
            }),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(saved, isEmpty);
      expect(find.text('/θ/'), findsWidgets);
      expect(find.text('Keep air flowing.'), findsOneWidget);
      expect(find.text('+17'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('speech-dna-drill-toggle-10')),
      );
      await tester.pumpAndSettle();

      expect(api.patchedDrills, [
        {'index': 10, 'completed': true},
        {'index': 20, 'completed': false},
        {'index': 30, 'completed': false},
      ]);

      await tester.tap(
        find.byKey(const ValueKey<String>('speech-dna-save-to-craft')),
      );
      await tester.pumpAndSettle();
      expect(saved, ['Both paths lead north.']);
    },
  );

  testWidgets('hides retry/complete action once round status is completed', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const overview = SpeechDnaOverview(
      status: SpeechDnaStatus.ready,
      language: 'en-US',
      focus: SpeechDnaFocus(phoneme: 'θ', sampleCount: 10),
      activeRound: SpeechDnaRound(
        id: 'done-1',
        targetPhoneme: 'θ',
        status: SpeechDnaRoundStatus.completed,
        baselineScore: 60,
        retestScore: 78,
        delta: 18,
        drills: [
          SpeechDnaDrill(index: 0, sentence: 'Think twice.', completed: true),
        ],
        retestSentence: 'North wind blows.',
      ),
    );

    await tester.pumpWidget(
      _harness(
        const PronunciationCheckupScreen(),
        overrides: [
          speechDnaOverviewProvider.overrideWith((ref) async => overview),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('speech-dna-complete-retest')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('speech-dna-drill-toggle-0')),
      findsNothing,
    );
    expect(find.text('+18'), findsOneWidget);
  });
}
