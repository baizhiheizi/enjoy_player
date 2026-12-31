import 'dart:async';

import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/api_providers.dart';
import 'package:enjoy_player/data/api/services/speech_dna_api.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/auth_required_callout.dart';
import 'package:enjoy_player/features/speech_dna/application/speech_dna_providers.dart';
import 'package:enjoy_player/features/speech_dna/domain/speech_dna_models.dart';
import 'package:enjoy_player/features/speech_dna/presentation/pronunciation_checkup_screen.dart';
import 'package:enjoy_player/features/speech_dna/presentation/widgets/speech_dna_audio_button.dart';
import 'package:enjoy_player/features/speech_dna/presentation/widgets/speech_dna_entry_cards.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

class _SignedOutAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedOut();
}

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

Widget _harness(
  Widget child, {
  List<Override> overrides = const [],
  AuthCtrl Function() authCtrlFactory = _SignedInAuthCtrl.new,
}) {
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
      authCtrlProvider.overrideWith(authCtrlFactory),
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
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('speech-dna-progress-fill')),
      findsOneWidget,
    );
    expect(find.text('4 of 10 samples'), findsOneWidget);
  });

  testWidgets('signed-out state shows AuthRequiredCallout instead of 0 of 0', (
    tester,
  ) async {
    await tester.pumpWidget(
      _harness(
        const PronunciationCheckupScreen(),
        authCtrlFactory: _SignedOutAuthCtrl.new,
      ),
    );
    await tester.pumpAndSettle();

    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(find.byType(AuthRequiredCallout), findsOneWidget);
    expect(find.text(l10n.authRequiredPronunciationBody), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('speech-dna-insufficient-view')),
      findsNothing,
    );
  });

  testWidgets('loading state renders scrollable shimmer skeleton', (
    tester,
  ) async {
    final completer = Completer<SpeechDnaOverview?>();
    await tester.pumpWidget(
      _harness(
        const PronunciationCheckupScreen(),
        overrides: [
          speechDnaOverviewProvider.overrideWith((ref) => completer.future),
        ],
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    expect(
      find.byKey(const ValueKey<String>('speech-dna-loading-skeleton')),
      findsOneWidget,
    );
    expect(find.byType(SkeletonTickerHost), findsOneWidget);
  });

  testWidgets(
    '360px phone layout renders IPA via NotoSans, 44px audio button without double tooltip, and stacks Home entry CTA',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final overview = SpeechDnaOverview(
        status: SpeechDnaStatus.ready,
        language: 'en-US',
        currentSamples: 12,
        requiredSamples: 10,
        focus: const SpeechDnaFocus(
          phoneme: 'θ',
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
        history: [
          SpeechDnaRound(
            id: 'h1',
            targetPhoneme: 'θ',
            status: SpeechDnaRoundStatus.completed,
            baselineScore: 55,
            retestScore: 72,
            delta: 17,
            completedAt: DateTime.utc(2026, 12, 20),
          ),
        ],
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

      expect(tester.takeException(), isNull);
      final phonemeText = tester.widget<Text>(find.text('/θ/').first);
      expect(phonemeText.style?.fontFamily, kNotoSansFamily);

      final audioBtn = find.byType(SpeechDnaAudioButton).first;
      expect(tester.getSize(audioBtn).height, greaterThanOrEqualTo(44));
      expect(
        find.descendant(of: audioBtn, matching: find.byType(Tooltip)),
        findsOneWidget,
      );

      await tester.pumpWidget(
        _harness(
          const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: SpeechDnaHomeEntryCard(),
            ),
          ),
          overrides: [
            speechDnaOverviewProvider.overrideWith((ref) async => overview),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final zhL10n = lookupAppLocalizations(const Locale('zh'));
      expect(zhL10n.speechDnaPauseAudioTooltip, '暂停播放');
    },
  );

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
