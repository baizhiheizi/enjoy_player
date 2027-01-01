import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/data/api/services/ai/craft_ai_api.dart';
import 'package:enjoy_player/data/api/services/api_providers.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/domain/craft_route.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_cache.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_controller.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/application/craft_entry_alignment.dart';
import 'package:enjoy_player/features/craft/application/craft_preferences_provider.dart';
import 'package:enjoy_player/features/craft/application/craft_preview_controller.dart';
import 'package:enjoy_player/features/craft/domain/craft_draft.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_preferences.dart';
import 'package:enjoy_player/features/craft/domain/craft_voice.dart';
import 'package:enjoy_player/features/craft/presentation/craft_screen.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_capturing_row.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_draft_review_dialog.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_empty_feed.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_entry_playback_controls.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_hold_to_talk_hud.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_narrow_input_row.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_text_composer_sheet.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_top_controls.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_wide_input_row.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/features/vocabulary/data/vocabulary_repository.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import '../../../fakes/fakes.dart';
import '../../../helpers/temp_dir_cleanup.dart';
import '../../../support/test_path_provider.dart';
import '../helpers/fake_craft_card_audio_engine.dart';

class _StubCraftPrefs extends CraftPreferencesCtrl {
  @override
  CraftPreferences build() => CraftPreferences.defaults;

  @override
  Future<CraftPreferences> load() async => state;

  @override
  Future<void> setVoice(String baseLang, String? voiceId) async {}

  @override
  Future<void> setReviewBeforeCraft(bool value) async {
    state = state.copyWith(reviewBeforeCraft: value);
  }
}

class _MultiLangVoiceCraftAiApi extends CraftAiApi {
  _MultiLangVoiceCraftAiApi()
    : super(
        ApiClient(
          httpClient: http.Client(),
          getBaseUrl: () async => 'https://enjoy.test',
          getAccessToken: () async => 'tok',
        ),
      );

  @override
  Future<CraftVoicesCatalog> fetchVoices({String? targetLanguage}) async {
    if (targetLanguage != null && targetLanguage.startsWith('ja')) {
      return const CraftVoicesCatalog(
        voices: [
          CraftVoiceSpec(
            id: 'ja-JP-NanamiNeural',
            label: 'Nanami (JP)',
            locale: 'ja-JP',
            provider: 'azure',
            tier: 'default',
            gender: 'female',
            proRequired: false,
          ),
        ],
        proUnlocked: false,
        defaultVoice: 'ja-JP-NanamiNeural',
        canonicalLocale: 'ja-JP',
      );
    }
    return const CraftVoicesCatalog(
      voices: kFallbackCraftVoices,
      proUnlocked: false,
      defaultVoice: 'en-US-AvaMultilingualNeural',
      canonicalLocale: 'en-US',
    );
  }
}

Future<ProviderContainer> _pumpScreen(
  WidgetTester tester, {
  required Size viewport,
  CraftReturnContext? returnContext,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final db = AppDatabase(executor: NativeDatabase.memory());
  addTearDown(db.close);
  final tempDir = Directory.systemTemp.createTempSync('craft_p1_polish_');
  addTearDown(() => deleteTempDir(tempDir));
  final originalPathProvider = PathProviderPlatform.instance;
  PathProviderPlatform.instance = TestPathProvider(tempDir.path);
  addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

  final container = ProviderContainer(
    overrides: [
      appDatabaseProvider.overrideWithValue(db),
      authCtrlProvider.overrideWith(
        () => FakeAuthCtrl.signedIn(
          profile: const UserProfile(
            id: 'u1',
            email: 'u1@example.com',
            name: 'U1',
          ),
        ),
      ),
      appPreferencesCtrlProvider.overrideWith(
        () => FakeAppPreferencesCtrl(
          initial: const AppPreferencesState(
            locale: Locale('en'),
            learningLanguage: 'en-US',
            nativeLanguage: 'zh-CN',
          ),
        ),
      ),
      craftPreferencesCtrlProvider.overrideWith(_StubCraftPrefs.new),
      craftAiApiProvider.overrideWithValue(_MultiLangVoiceCraftAiApi()),
      craftEntriesApiProvider.overrideWithValue(FakeCraftEntriesApi()),
      craftAudioCacheProvider.overrideWithValue(
        CraftAudioCache(
          httpClient: MockClient(
            (_) async => http.Response.bytes([73, 68, 51, 1], 200),
          ),
          resolveCacheDir: () async => tempDir,
        ),
      ),
      craftEntryAlignmentRunnerProvider.overrideWithValue(
        ({required audioFile, required text, required language}) async => null,
      ),
      craftCardAudioEngineFactoryProvider.overrideWithValue(
        FakeCraftCardAudioEngine.new,
      ),
      syncEnqueueProvider.overrideWithValue((_, _, _) async {}),
      vocabularyRepositoryProvider.overrideWithValue(VocabularyRepository(db)),
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('en'),
        theme: buildAppTheme(),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: CraftScreen(returnContext: returnContext),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  for (final width in [700.0, 900.0]) {
    testWidgets(
      '${width.toInt()}px desktop window renders CraftWideInputRow instead of phone dock',
      (tester) async {
        await _pumpScreen(tester, viewport: Size(width, 720));

        expect(find.byType(CraftWideInputRow), findsOneWidget);
        expect(find.byType(CraftNarrowInputRow), findsNothing);
      },
    );
  }

  testWidgets(
    '360px CraftTopBar renders compact mobile voice label without overflow or voice pill shadow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          theme: buildAppTheme(),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: CraftTopBar(
              isWide: false,
              showBackButton: true,
              targetLanguage: 'en-US',
              activeVoice: kFallbackCraftVoices.first,
              showIpa: true,
              todayCount: 2,
              isDailyEchoActive: false,
              onBack: () {},
              onToggleIpa: () {},
              onPickLanguageVoice: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byIcon(EnjoyIcons.volume), findsOneWidget);
      expect(find.text('Ava · US'), findsOneWidget);
      expect(find.text('Ava (US · Natural)'), findsNothing);
      final voiceContainer = tester.widget<Container>(
        find
            .descendant(
              of: find.byKey(const ValueKey('craft-lang-voice-pill')),
              matching: find.byType(Container),
            )
            .first,
      );
      expect((voiceContainer.decoration! as ShapeDecoration).shadows, isNull);
      final tooltip = tester.widget<Tooltip>(
        find.ancestor(
          of: find.byKey(const ValueKey('craft-lang-voice-pill')),
          matching: find.byType(Tooltip),
        ),
      );
      expect(tooltip.message, 'Ava (US · Natural)');
    },
  );

  test('CraftVoiceSpec.compactLabel formats concise short name and region', () {
    expect(kFallbackCraftVoices[0].compactLabel, 'Ava · US');
    expect(kFallbackCraftVoices[1].compactLabel, 'Andrew · US');
    expect(kFallbackCraftVoices[2].compactLabel, 'Sonia · UK');
    const jpVoice = CraftVoiceSpec(
      id: 'ja-JP-NanamiNeural',
      label: 'Nanami (JP)',
      locale: 'ja-JP',
      provider: 'azure',
      tier: 'default',
      gender: 'female',
      proRequired: false,
    );
    expect(jpVoice.compactLabel, 'Nanami · JP');
    const minimaxVoice = CraftVoiceSpec(
      id: 'English_expressive_narrator',
      label: 'MiniMax Pro Narrator',
      locale: 'en-US',
      provider: 'minimax',
      tier: 'pro',
      gender: 'male',
      proRequired: true,
    );
    expect(minimaxVoice.compactLabel, 'MiniMax Pro Narrator · US');
  });

  testWidgets(
    '375px CraftEntryPlaybackControls keeps Play, Shadow, and quiet 1.0x speed pill on one row',
    (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      Widget buildControls({required bool speedIsSlow}) => MaterialApp(
        locale: const Locale('en'),
        theme: buildAppTheme(),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: CraftEntryPlaybackControls(
              isPlaying: false,
              isLoadingAudio: false,
              isRecordingEcho: false,
              isAssessingEcho: false,
              isEchoBusy: false,
              isPlayingTake: false,
              speedIsSlow: speedIsSlow,
              hasTake: false,
              bestPronunciationScore: null,
              practiceCount: 0,
              hasAssessmentDetail: false,
              assessmentAccuracy: 0,
              assessmentCompleteness: 0,
              assessmentFluency: 0,
              assessmentProsody: null,
              onTriggerPlay: () {},
              onToggleSpeed: () {},
              onToggleMiniEcho: () {},
              onToggleTakePlayback: () {},
              onViewAssessment: (_) {},
            ),
          ),
        ),
      );

      await tester.pumpWidget(buildControls(speedIsSlow: false));
      await tester.pumpAndSettle();

      final playCenter = tester.getCenter(find.byTooltip('Play'));
      final shadowFinder = find.byKey(
        const ValueKey('craft-shadow-record-pill'),
      );
      final speedFinder = find.byKey(const ValueKey('craft-speed-pill'));
      final shadowCenter = tester.getCenter(shadowFinder);
      final speedCenter = tester.getCenter(speedFinder);
      final speedSize = tester.getSize(speedFinder);

      expect((playCenter.dy - shadowCenter.dy).abs(), lessThan(1));
      expect((playCenter.dy - speedCenter.dy).abs(), lessThan(1));
      expect(speedSize.width, lessThan(100));

      final quietContainer = tester.widget<Container>(
        find
            .descendant(of: speedFinder, matching: find.byType(Container))
            .first,
      );
      final quietDecoration = quietContainer.decoration! as ShapeDecoration;
      expect(quietDecoration.color, Colors.transparent);

      await tester.pumpWidget(buildControls(speedIsSlow: true));
      await tester.pumpAndSettle();

      final slowContainer = tester.widget<Container>(
        find
            .descendant(of: speedFinder, matching: find.byType(Container))
            .first,
      );
      final slowDecoration = slowContainer.decoration! as ShapeDecoration;
      final tokens = buildAppTheme().extension<EnjoyThemeTokens>()!;
      expect(slowDecoration.color, tokens.originalSoft);
    },
  );

  testWidgets(
    '375px CraftEntryPlaybackControls keeps primary controls together and wraps take/score cleanly at 0.85x',
    (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var replayTaps = 0;
      var assessmentTaps = 0;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          theme: buildAppTheme(),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
              child: CraftEntryPlaybackControls(
                isPlaying: false,
                isLoadingAudio: false,
                isRecordingEcho: false,
                isAssessingEcho: false,
                isEchoBusy: false,
                isPlayingTake: false,
                speedIsSlow: true,
                hasTake: true,
                bestPronunciationScore: 88,
                practiceCount: 2,
                hasAssessmentDetail: false,
                assessmentAccuracy: 0,
                assessmentCompleteness: 0,
                assessmentFluency: 0,
                assessmentProsody: null,
                onTriggerPlay: () {},
                onToggleSpeed: () {},
                onToggleMiniEcho: () {},
                onToggleTakePlayback: () => replayTaps++,
                onViewAssessment: (_) => assessmentTaps++,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final playCenter = tester.getCenter(find.byTooltip('Play'));
      final shadowCenter = tester.getCenter(
        find.byKey(const ValueKey('craft-shadow-record-pill')),
      );
      final speedFinder = find.byKey(const ValueKey('craft-speed-pill'));
      final speedCenter = tester.getCenter(speedFinder);
      final replayFinder = find.byTooltip('Play my recording');
      final scoreFinder = find.byTooltip('View pronunciation assessment');
      final replayCenter = tester.getCenter(replayFinder);
      final scoreCenter = tester.getCenter(scoreFinder);

      expect((playCenter.dy - shadowCenter.dy).abs(), lessThan(1));
      expect((playCenter.dy - speedCenter.dy).abs(), lessThan(1));
      expect(tester.getSize(speedFinder).width, lessThan(100));
      expect(replayCenter.dy, greaterThan(playCenter.dy + 20));
      expect((replayCenter.dy - scoreCenter.dy).abs(), lessThan(1));

      await tester.tap(replayFinder);
      await tester.tap(scoreFinder);
      await tester.pump();
      expect(replayTaps, 1);
      expect(assessmentTaps, 1);
    },
  );

  testWidgets(
    'player-launched phone Craft collapses banner back button and opens composer on Use this line',
    (tester) async {
      await _pumpScreen(
        tester,
        viewport: const Size(390, 844),
        returnContext: const CraftReturnContext(
          mediaId: 'm1',
          positionSec: 4.0,
          lineIndex: 0,
          quoteText: 'Let us circle back tomorrow.',
        ),
      );

      expect(find.text('Back to player'), findsNothing);
      await tester.tap(find.text('Use this line'));
      await tester.pumpAndSettle();

      expect(find.text('Write a thought'), findsOneWidget);
      expect(find.text('Let us circle back tomorrow.'), findsWidgets);
    },
  );

  testWidgets(
    '360px CraftCapturingRow uses 2-tier layout without overflow and switches Stop to Done at limit',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var pauseCalls = 0;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          theme: buildAppTheme(),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(12),
              child: CraftCapturingRow(
                amplitude: ValueNotifier<double>(-25),
                maxSeconds: 180,
                asrCreditsPerMinute: 640,
                isCapturing: true,
                isLimitReached: true,
                getElapsedMs: () => 180000,
                onPause: () => pauseCalls++,
                onResume: () {},
                onCancel: () {},
                onStop: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Done'), findsOneWidget);
      expect(find.text('Stop'), findsNothing);

      await tester.tap(
        find.byKey(const ValueKey('craft-capture-pause-toggle')),
      );
      await tester.pump();
      expect(pauseCalls, 0);
    },
  );

  testWidgets(
    'CraftHoldToTalkHud shows review copy when reviewBeforeCraft is true',
    (tester) async {
      final mode = ValueNotifier<CraftHoldGestureMode>(
        CraftHoldGestureMode.send,
      );
      final limit = ValueNotifier<bool>(false);
      addTearDown(mode.dispose);
      addTearDown(limit.dispose);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          theme: buildAppTheme(),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: CraftHoldToTalkHud(
              amplitude: ValueNotifier<double>(-30),
              gestureMode: mode,
              limitReached: limit,
              reviewBeforeCraft: true,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Release to review draft'), findsOneWidget);
      expect(find.text('Release to send'), findsNothing);
    },
  );

  testWidgets(
    'voice sheet reloads voices live on language tap without closing and hides vendor name',
    (tester) async {
      await _pumpScreen(tester, viewport: const Size(900, 760));

      await tester.tap(find.byKey(const ValueKey('craft-lang-voice-pill')));
      await tester.pumpAndSettle();

      expect(find.textContaining('AZURE'), findsNothing);
      expect(
        find.byKey(const ValueKey('craft-sheet-review-toggle')),
        findsOneWidget,
      );

      await tester.tap(find.text('Japanese'));
      await tester.pumpAndSettle();

      expect(find.text('Language & voice'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.text('Nanami (JP)'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Draft Review surfaces limitReached banner and header Close button',
    (tester) async {
      final container = ProviderContainer(
        overrides: [
          craftEntriesControllerProvider.overrideWith(
            _LimitReachedDraftCtrl.new,
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: const Locale('en'),
            theme: buildAppTheme(),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => unawaited(
                    showCraftDraftReviewModal(context: context, isWide: false),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('craft-draft-limit-reached')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('craft-draft-review-close')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('craft-draft-review-close')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('craft-draft-limit-reached')),
        findsNothing,
      );
    },
  );

  testWidgets('CraftTextComposerSheet inserts pasted text at cursor position', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.getData') {
          return const <String, dynamic>{'text': 'very '};
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('en'),
          theme: buildAppTheme(),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => unawaited(
                  showCraftTextComposerSheet(
                    context: context,
                    initialText: 'Hello world',
                    inspirationPrompts: const [],
                  ),
                ),
                child: const Text('OpenComposer'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('OpenComposer'));
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(find.byType(TextField));
    field.controller!.selection = const TextSelection.collapsed(offset: 6);
    await tester.tap(find.text('Paste'));
    await tester.pump();

    expect(field.controller!.text, 'Hello very world');
    expect(field.controller!.selection.baseOffset, 11);
  });

  testWidgets(
    'CraftTextComposerSheet is frameless, discloses hints progressively, puts Send in header, and scrolls prompts horizontally',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            locale: const Locale('en'),
            theme: buildAppTheme(),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => unawaited(
                    showCraftTextComposerSheet(
                      context: context,
                      initialText: '',
                      inspirationPrompts: const ['Prompt A', 'Prompt B'],
                    ),
                  ),
                  child: const Text('OpenComposer'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OpenComposer'));
      await tester.pumpAndSettle();

      final field = tester.widget<TextField>(find.byType(TextField));
      final decoration = field.decoration!;
      expect(decoration.filled, isFalse);
      expect(decoration.border, InputBorder.none);
      expect(decoration.enabledBorder, InputBorder.none);
      expect(decoration.focusedBorder, InputBorder.none);
      expect(decoration.disabledBorder, InputBorder.none);
      expect(decoration.errorBorder, InputBorder.none);
      expect(decoration.focusedErrorBorder, InputBorder.none);
      expect(decoration.contentPadding, EdgeInsets.zero);
      expect(decoration.hintText, 'Write what you want to say...');

      expect(
        find.byKey(const ValueKey('craft-composer-long-hint')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('craft-composer-char-count')),
        findsNothing,
      );
      expect(find.text('0'), findsNothing);
      expect(find.byKey(const ValueKey('craft-composer-send')), findsOneWidget);
      final cancelCenter = tester.getCenter(find.text('Cancel'));
      final sendCenter = tester.getCenter(
        find.byKey(const ValueKey('craft-composer-send')),
      );
      expect((cancelCenter.dy - sendCenter.dy).abs(), lessThan(2));
      expect(sendCenter.dx, greaterThan(cancelCenter.dx));

      final promptScroll = tester.widget<SingleChildScrollView>(
        find.byKey(const ValueKey('craft-composer-prompts')),
      );
      expect(promptScroll.scrollDirection, Axis.horizontal);

      await tester.enterText(find.byType(TextField), 'a' * 185);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('craft-composer-long-hint')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('craft-composer-char-count')),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextField), 'a' * 260);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('craft-composer-long-hint')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('craft-composer-char-count')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'CraftWideInputRow TextField disables theme fill and all borders',
    (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      final amplitude = ValueNotifier<double>(-30);
      addTearDown(amplitude.dispose);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          theme: buildAppTheme(),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: CraftWideInputRow(
              controller: controller,
              isBusy: false,
              voiceBlocked: false,
              isCaptureActive: false,
              amplitude: amplitude,
              isVoiceLimitReached: false,
              onStartCapture: () {},
              onStopCapture: () {},
              onCancelCapture: () {},
              onSubmittedText: () {},
              onOpenTextComposer: () {},
            ),
          ),
        ),
      );
      await tester.pump();

      final field = tester.widget<TextField>(find.byType(TextField));
      final decoration = field.decoration!;
      expect(decoration.filled, isFalse);
      expect(decoration.border, InputBorder.none);
      expect(decoration.enabledBorder, InputBorder.none);
      expect(decoration.focusedBorder, InputBorder.none);
      expect(decoration.disabledBorder, InputBorder.none);
      expect(decoration.errorBorder, InputBorder.none);
      expect(decoration.focusedErrorBorder, InputBorder.none);
      expect(decoration.contentPadding, EdgeInsets.zero);
    },
  );

  testWidgets('cold-start AsyncLoading does not flash CraftEmptyFeed', (
    tester,
  ) async {
    final streamController = StreamController<List<CraftEntryModel>>();
    addTearDown(streamController.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          craftEntriesControllerProvider.overrideWith(_IdleCraftCtrl.new),
          craftEntriesStreamProvider.overrideWith(
            (ref) => streamController.stream,
          ),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          theme: buildAppTheme(),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const CraftScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('craft-feed-loading')), findsOneWidget);
    expect(find.byType(CraftEmptyFeed), findsNothing);

    streamController.add(const []);
    await tester.pumpAndSettle();
    expect(find.byType(CraftEmptyFeed), findsOneWidget);
  });

  testWidgets(
    'dark-mode CraftReviewBeforeTogglePill and CraftHoldToTalkHud use onPrimary and onError foregrounds',
    (tester) async {
      final darkTheme = buildAppTheme(Brightness.dark);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          theme: darkTheme,
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: CraftReviewBeforeTogglePill(enabled: true, onTap: () {}),
          ),
        ),
      );
      await tester.pump();

      final checkIcon = tester.widget<Icon>(find.byIcon(EnjoyIcons.check));
      expect(checkIcon.color, darkTheme.colorScheme.onPrimary);
      expect(checkIcon.color, isNot(Colors.white));

      final mode = ValueNotifier<CraftHoldGestureMode>(
        CraftHoldGestureMode.lock,
      );
      final limit = ValueNotifier<bool>(false);
      final amplitude = ValueNotifier<double>(-25);
      addTearDown(mode.dispose);
      addTearDown(limit.dispose);
      addTearDown(amplitude.dispose);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          theme: darkTheme,
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: CraftHoldToTalkHud(
              amplitude: amplitude,
              gestureMode: mode,
              limitReached: limit,
              asrCreditsPerMinute: 640,
              getElapsedMs: () => 5000,
            ),
          ),
        ),
      );
      await tester.pump();

      final lockIcon = tester.widget<Icon>(find.byIcon(EnjoyIcons.lock));
      expect(lockIcon.color, darkTheme.colorScheme.onPrimary);
      final lockText = tester.widget<Text>(
        find
            .descendant(
              of: find.byKey(const ValueKey('craft-hold-lock-pill')),
              matching: find.byType(Text),
            )
            .first,
      );
      expect(lockText.style?.color, darkTheme.colorScheme.onPrimary);

      mode.value = CraftHoldGestureMode.cancel;
      await tester.pump();

      final cancelText = tester.widget<Text>(
        find
            .descendant(
              of: find.byKey(const ValueKey('craft-hold-cancel-pill')),
              matching: find.byType(Text),
            )
            .first,
      );
      expect(cancelText.style?.color, darkTheme.colorScheme.onError);
      expect(cancelText.style?.color, isNot(Colors.white));
    },
  );
}

class _LimitReachedDraftCtrl extends CraftEntriesController {
  @override
  CraftEntriesState build() => const CraftEntriesState(
    draftReview: CraftDraftReviewState(
      draft: CraftPreparedDraft(
        rawText: 'Recorded text.',
        cleanedText: 'Recorded text.',
        inputMode: CraftInputMode.nativeOrMixed,
        suggestedRoute: CraftSuggestedRoute.card,
        estimatedCredits: CraftEstimatedCredits(
          card: 100,
          libraryAudio: 0,
          extractCards: 0,
        ),
      ),
      inputKind: CraftInputKind.voice,
      limitReached: true,
    ),
  );
}

class _IdleCraftCtrl extends CraftEntriesController {
  @override
  CraftEntriesState build() => const CraftEntriesState();

  @override
  Future<void> stopAllPlayback() async {}

  @override
  Future<void> cancelActiveCapture() async {}
}
