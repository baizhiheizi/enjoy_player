import 'dart:convert';

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_entry_card.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/gestures.dart' show TapGestureRecognizer;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

CraftEntryModel _entry({
  String? takePath,
  double? bestScore,
  String? alignmentJson,
  String? lastAssessmentJson,
  List<CraftHighlight> highlights = const [],
}) => CraftEntryModel(
  id: 'entry-1',
  inputKind: CraftInputKind.text,
  inputMode: CraftInputMode.nativeOrMixed,
  sourceText: '时间太紧了',
  targetLanguage: 'en-US',
  naturalText: 'The timeline is too tight.',
  conciseText: 'Too tight.',
  formalText: 'Our timeline is quite constrained.',
  alignmentJson: alignmentJson,
  bestPronunciationScore: bestScore,
  practiceCount: bestScore == null ? 0 : 3,
  lastTakePath: takePath,
  highlights: highlights,
  lastAssessmentJson: lastAssessmentJson,
  lastAssessmentVariant: lastAssessmentJson != null
      ? CraftVariant.natural
      : null,
  createdAt: DateTime.utc(2026, 12, 7, 9),
  updatedAt: DateTime.utc(2026, 12, 7, 9),
);

String _sampleAssessmentJson() => jsonEncode({
  'NBest': [
    {
      'PronunciationAssessment': {
        'PronScore': 90,
        'AccuracyScore': 95,
        'CompletenessScore': 100,
        'FluencyScore': 92,
        'ProsodyScore': 91,
      },
      'Words': [
        {
          'Word': 'The',
          'PronunciationAssessment': {'AccuracyScore': 96, 'ErrorType': 'None'},
        },
        {
          'Word': 'timeline',
          'PronunciationAssessment': {
            'AccuracyScore': 68,
            'ErrorType': 'Mispronunciation',
          },
        },
      ],
    },
  ],
});

Widget _wrap(Widget child) => MaterialApp(
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('en'),
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  CraftEntryCard card({
    required CraftEntryModel entry,
    bool isFocused = true,
    bool showIpa = true,
    bool isEchoBusy = false,
    CraftMiniEchoFeedback? feedback,
    required VoidCallback onToggleTakePlayback,
    required ValueChanged<int?> onViewAssessment,
    ValueChanged<Duration>? onTapSentence,
    ValueChanged<Duration>? onTapSentenceSlow,
    required VoidCallback onFocus,
    VoidCallback? onDelete,
    Future<bool> Function(CraftHighlight highlight)? onSaveChunk,
    Future<void> Function()? onSaveToLibrary,
    Future<void> Function()? onDownloadAudio,
  }) => CraftEntryCard(
    entry: entry,
    isPlaying: false,
    playingSpeed: 1.0,
    isLoadingAudio: false,
    isRecordingEcho: false,
    isAssessingEcho: false,
    isEchoBusy: isEchoBusy,
    isDailyEchoFocused: false,
    isFocused: isFocused,
    isPlayingTake: false,
    showIpa: showIpa,
    miniEchoFeedback: feedback,
    onPlay: () {},
    onPlaySlow: () {},
    onSelectVariant: (_) {},
    onToggleMiniEcho: () {},
    onToggleTakePlayback: onToggleTakePlayback,
    onViewAssessment: onViewAssessment,
    onTapSentence: onTapSentence,
    onTapSentenceSlow: onTapSentenceSlow,
    onFocus: onFocus,
    onSaveChunk: onSaveChunk ?? (_) async => true,
    onSaveToLibrary: onSaveToLibrary,
    onDownloadAudio: onDownloadAudio,
    onEditSource: (_, {contextNote, includeContextNote = false}) async => true,
    onDelete: onDelete ?? () {},
  );

  Future<void> openMoreMenu(WidgetTester tester) async {
    await tester.tap(find.byTooltip('More actions'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('shows violet take replay button only when a take is retained', (
    tester,
  ) async {
    var replayTaps = 0;
    await tester.pumpWidget(
      _wrap(
        card(
          entry: _entry(),
          onToggleTakePlayback: () => replayTaps++,
          onViewAssessment: (_) {},
          onFocus: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Play my recording'), findsNothing);

    await tester.pumpWidget(
      _wrap(
        card(
          entry: _entry(takePath: '/tmp/craft_echo_entry-1.wav'),
          onToggleTakePlayback: () => replayTaps++,
          onViewAssessment: (_) {},
          onFocus: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Play my recording'), findsOneWidget);

    await tester.tap(find.byTooltip('Play my recording'));
    await tester.pumpAndSettle();
    expect(replayTaps, 1);
  });

  testWidgets('unscored retained take offers a touch retry action', (
    tester,
  ) async {
    var assessmentTaps = 0;
    await tester.pumpWidget(
      _wrap(
        card(
          entry: _entry(takePath: '/tmp/craft_echo_entry-1.wav'),
          onToggleTakePlayback: () {},
          onViewAssessment: (_) => assessmentTaps++,
          onFocus: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Run pronunciation assessment'), findsOneWidget);
    await tester.tap(find.text('Run pronunciation assessment'));
    await tester.pumpAndSettle();
    expect(assessmentTaps, 1);
  });

  testWidgets('score badge and inline Azure metrics open full report', (
    tester,
  ) async {
    int? openedWithWordIndex = -1;
    var openCalls = 0;
    var focusTaps = 0;
    final entry = _entry(
      bestScore: 90,
      lastAssessmentJson: _sampleAssessmentJson(),
    );
    final feedback = craftStoredMiniEchoFeedback(entry);

    await tester.pumpWidget(
      _wrap(
        card(
          entry: entry,
          feedback: feedback,
          onToggleTakePlayback: () {},
          onViewAssessment: (idx) {
            openCalls++;
            openedWithWordIndex = idx;
          },
          onFocus: () => focusTaps++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('90'), findsOneWidget);
    expect(find.text('×3'), findsOneWidget);
    expect(find.text('Full report'), findsOneWidget);
    expect(find.text('95'), findsOneWidget);

    await tester.tap(find.text('Full report'));
    await tester.pumpAndSettle();
    expect(openCalls, 1);
    expect(openedWithWordIndex, isNull);

    await tester.tap(find.text('时间太紧了'));
    await tester.pumpAndSettle();
    expect(focusTaps, greaterThan(0));
  });

  testWidgets(
    'renders stacked IPA when alignment phones exist and showIpa is true',
    (tester) async {
      final alignmentJson = jsonEncode([
        {
          'word': 'The',
          'startMs': 0,
          'endMs': 200,
          'phones': ['ð', 'ə'],
        },
        {
          'word': 'timeline',
          'startMs': 200,
          'endMs': 700,
          'phones': ['t', 'aɪ', 'm', 'l', 'aɪ', 'n'],
        },
        {
          'word': 'is',
          'startMs': 700,
          'endMs': 850,
          'phones': ['ɪ', 'z'],
        },
        {
          'word': 'too',
          'startMs': 850,
          'endMs': 1000,
          'phones': ['t', 'u'],
        },
        {
          'word': 'tight',
          'startMs': 1000,
          'endMs': 1300,
          'phones': ['t', 'aɪ', 't'],
        },
      ]);
      final entry = _entry(
        bestScore: 90,
        alignmentJson: alignmentJson,
        lastAssessmentJson: _sampleAssessmentJson(),
      );
      final feedback = craftStoredMiniEchoFeedback(entry);
      int? tappedWordIndex;

      await tester.pumpWidget(
        _wrap(
          card(
            entry: entry,
            showIpa: true,
            feedback: feedback,
            onToggleTakePlayback: () {},
            onViewAssessment: (idx) => tappedWordIndex = idx,
            onFocus: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('timeline'), findsOneWidget);
      expect(find.text('tight.'), findsOneWidget);
      expect(find.text('taɪmlaɪn'), findsOneWidget);

      await tester.tap(find.text('timeline'));
      await tester.pumpAndSettle();
      expect(tappedWordIndex, 1);
    },
  );

  testWidgets(
    'unfocused card renders compact peek state without practice controls',
    (tester) async {
      var focusTaps = 0;
      await tester.pumpWidget(
        _wrap(
          card(
            entry: _entry(bestScore: 90),
            isFocused: false,
            onToggleTakePlayback: () {},
            onViewAssessment: (_) {},
            onFocus: () => focusTaps++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('The timeline is too tight.'), findsOneWidget);
      expect(find.text('Natural'), findsNothing);
      expect(find.text('1.0×'), findsNothing);

      await tester.tap(find.text('The timeline is too tight.'));
      await tester.pumpAndSettle();
      expect(focusTaps, 1);
    },
  );

  testWidgets('retry assessment bar fits 360px phone width without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    var taps = 0;
    await tester.pumpWidget(
      _wrap(
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: card(
            entry: _entry(takePath: '/tmp/craft_echo_entry-1.wav'),
            onToggleTakePlayback: () {},
            onViewAssessment: (_) => taps++,
            onFocus: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Run pronunciation assessment'), findsOneWidget);
    await tester.tap(find.text('Run pronunciation assessment'));
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

  testWidgets(
    'duplicate word feedback flags only the mispronounced occurrence by index',
    (tester) async {
      final assessmentJson = jsonEncode({
        'NBest': [
          {
            'PronunciationAssessment': {
              'PronScore': 78,
              'AccuracyScore': 80,
              'CompletenessScore': 100,
              'FluencyScore': 76,
            },
            'Words': [
              {
                'Word': 'I',
                'PronunciationAssessment': {
                  'AccuracyScore': 96,
                  'ErrorType': 'None',
                },
              },
              {
                'Word': 'had',
                'PronunciationAssessment': {
                  'AccuracyScore': 95,
                  'ErrorType': 'None',
                },
              },
              {
                'Word': 'had',
                'PronunciationAssessment': {
                  'AccuracyScore': 42,
                  'ErrorType': 'Mispronunciation',
                },
                'Phonemes': [
                  {
                    'Phoneme': 'h',
                    'PronunciationAssessment': {'AccuracyScore': 90},
                  },
                  {
                    'Phoneme': 'æ',
                    'PronunciationAssessment': {'AccuracyScore': 35},
                  },
                  {
                    'Phoneme': 'd',
                    'PronunciationAssessment': {'AccuracyScore': 40},
                  },
                ],
              },
              {
                'Word': 'enough',
                'PronunciationAssessment': {
                  'AccuracyScore': 92,
                  'ErrorType': 'None',
                },
              },
            ],
          },
        ],
      });
      final entry = CraftEntryModel(
        id: 'entry-dup',
        inputKind: CraftInputKind.text,
        inputMode: CraftInputMode.nativeOrMixed,
        sourceText: '我受够了',
        targetLanguage: 'en-US',
        naturalText: 'I had had enough.',
        conciseText: '',
        formalText: '',
        bestPronunciationScore: 78,
        practiceCount: 1,
        lastAssessmentJson: assessmentJson,
        lastAssessmentVariant: CraftVariant.natural,
        createdAt: DateTime.utc(2026, 12, 7, 9),
        updatedAt: DateTime.utc(2026, 12, 7, 9),
      );
      final feedback = craftStoredMiniEchoFeedback(entry);
      int? tappedIdx;

      await tester.pumpWidget(
        _wrap(
          card(
            entry: entry,
            showIpa: true,
            feedback: feedback,
            onToggleTakePlayback: () {},
            onViewAssessment: (idx) => tappedIdx = idx,
            onFocus: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      final hadFinder = find.text('had');
      expect(hadFinder, findsNWidgets(2));
      await tester.tap(hadFinder.first);
      await tester.pumpAndSettle();
      expect(tappedIdx, isNull);

      await tester.tap(hadFinder.last);
      await tester.pumpAndSettle();
      expect(tappedIdx, 2);
    },
  );

  testWidgets('non-Latin flagged words match and pass exact word index', (
    tester,
  ) async {
    final assessmentJson = jsonEncode({
      'NBest': [
        {
          'PronunciationAssessment': {
            'PronScore': 72,
            'AccuracyScore': 74,
            'CompletenessScore': 100,
            'FluencyScore': 70,
          },
          'Words': [
            {
              'Word': '今日',
              'PronunciationAssessment': {
                'AccuracyScore': 95,
                'ErrorType': 'None',
              },
            },
            {
              'Word': '天気',
              'PronunciationAssessment': {
                'AccuracyScore': 45,
                'ErrorType': 'Mispronunciation',
              },
              'Phonemes': [
                {
                  'Phoneme': 't',
                  'PronunciationAssessment': {'AccuracyScore': 45},
                },
                {
                  'Phoneme': 'e',
                  'PronunciationAssessment': {'AccuracyScore': 45},
                },
              ],
            },
          ],
        },
      ],
    });
    final entry = CraftEntryModel(
      id: 'entry-ja',
      inputKind: CraftInputKind.text,
      inputMode: CraftInputMode.nativeOrMixed,
      sourceText: '今天天气',
      targetLanguage: 'ja-JP',
      naturalText: '今日 天気',
      conciseText: '',
      formalText: '',
      bestPronunciationScore: 72,
      practiceCount: 1,
      lastAssessmentJson: assessmentJson,
      lastAssessmentVariant: CraftVariant.natural,
      createdAt: DateTime.utc(2026, 12, 7, 9),
      updatedAt: DateTime.utc(2026, 12, 7, 9),
    );
    final feedback = craftStoredMiniEchoFeedback(entry);
    int? tappedIdx;

    await tester.pumpWidget(
      _wrap(
        card(
          entry: entry,
          showIpa: true,
          feedback: feedback,
          onToggleTakePlayback: () {},
          onViewAssessment: (idx) => tappedIdx = idx,
          onFocus: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('天気'));
    await tester.pumpAndSettle();
    expect(tappedIdx, 1);
  });

  testWidgets(
    'unsegmented Japanese sentence highlights flagged word and passes Azure index',
    (tester) async {
      final assessmentJson = jsonEncode({
        'NBest': [
          {
            'PronunciationAssessment': {
              'PronScore': 76,
              'AccuracyScore': 78,
              'CompletenessScore': 100,
              'FluencyScore': 75,
            },
            'Words': [
              {
                'Word': '今日',
                'PronunciationAssessment': {
                  'AccuracyScore': 95,
                  'ErrorType': 'None',
                },
              },
              {
                'Word': 'は',
                'PronunciationAssessment': {
                  'AccuracyScore': 95,
                  'ErrorType': 'None',
                },
              },
              {
                'Word': 'いい',
                'PronunciationAssessment': {
                  'AccuracyScore': 95,
                  'ErrorType': 'None',
                },
              },
              {
                'Word': '天気',
                'PronunciationAssessment': {
                  'AccuracyScore': 42,
                  'ErrorType': 'Mispronunciation',
                },
                'Phonemes': [
                  {
                    'Phoneme': 't',
                    'PronunciationAssessment': {'AccuracyScore': 42},
                  },
                ],
              },
              {
                'Word': 'です',
                'PronunciationAssessment': {
                  'AccuracyScore': 95,
                  'ErrorType': 'None',
                },
              },
            ],
          },
        ],
      });
      final entry = CraftEntryModel(
        id: 'entry-ja-unseg',
        inputKind: CraftInputKind.text,
        inputMode: CraftInputMode.nativeOrMixed,
        sourceText: '今天天气不错',
        targetLanguage: 'ja-JP',
        naturalText: '今日はいい天気です。',
        conciseText: '',
        formalText: '',
        bestPronunciationScore: 76,
        practiceCount: 1,
        lastAssessmentJson: assessmentJson,
        lastAssessmentVariant: CraftVariant.natural,
        createdAt: DateTime.utc(2026, 12, 7, 9),
        updatedAt: DateTime.utc(2026, 12, 7, 9),
      );
      final feedback = craftStoredMiniEchoFeedback(entry);
      int? tappedIdx;

      await tester.pumpWidget(
        _wrap(
          card(
            entry: entry,
            showIpa: true,
            feedback: feedback,
            onToggleTakePlayback: () {},
            onViewAssessment: (idx) => tappedIdx = idx,
            onFocus: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('天気'));
      await tester.pumpAndSettle();
      expect(tappedIdx, 3);
    },
  );

  testWidgets('retry assessment bar is disabled while isEchoBusy is true', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      _wrap(
        card(
          entry: _entry(takePath: '/tmp/craft_echo_entry-1.wav'),
          isEchoBusy: true,
          onToggleTakePlayback: () {},
          onViewAssessment: (_) => taps++,
          onFocus: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Run pronunciation assessment'));
    await tester.pumpAndSettle();
    expect(taps, 0);
  });

  testWidgets('four-bar meter follows canonical score level boundaries', (
    tester,
  ) async {
    Future<int> filledBarsFor(double score) async {
      await tester.pumpWidget(
        _wrap(
          card(
            entry: _entry(bestScore: score),
            onToggleTakePlayback: () {},
            onViewAssessment: (_) {},
            onFocus: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      final bars = tester
          .widgetList<DecoratedBox>(find.byType(DecoratedBox))
          .where((box) {
            final decoration = box.decoration;
            return decoration is BoxDecoration &&
                decoration.borderRadius == BorderRadius.circular(2);
          })
          .where((box) {
            final size = tester.getSize(find.byWidget(box));
            return size.width == 2.5 &&
                const [4.0, 6.0, 8.0, 10.0].contains(size.height);
          })
          .toList();
      expect(bars, hasLength(4));

      final colors = bars
          .map((box) => (box.decoration as BoxDecoration).color)
          .toList();
      return colors.where((color) => color == colors.first).length;
    }

    expect(await filledBarsFor(60), 1);
    expect(await filledBarsFor(61), 2);
    expect(await filledBarsFor(80), 2);
    expect(await filledBarsFor(81), 3);
    expect(await filledBarsFor(90), 3);
    expect(await filledBarsFor(91), 4);
  });

  testWidgets('more menu delete dispatches onDelete', (tester) async {
    var deletes = 0;
    await tester.pumpWidget(
      _wrap(
        card(
          entry: _entry(
            highlights: const [
              CraftHighlight(phrase: 'too tight', note: '时间太紧'),
            ],
          ),
          onToggleTakePlayback: () {},
          onViewAssessment: (_) {},
          onFocus: () {},
          onDelete: () => deletes++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await openMoreMenu(tester);
    expect(find.text('Edit & re-craft'), findsWidgets);
    expect(find.text('Copy expression'), findsOneWidget);
    expect(find.text('Save all phrases'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(deletes, 1);
  });

  testWidgets('more menu save all saves every highlight', (tester) async {
    final saved = <String>[];
    await tester.pumpWidget(
      _wrap(
        card(
          entry: _entry(
            highlights: const [
              CraftHighlight(phrase: 'too tight', note: '时间太紧'),
              CraftHighlight(phrase: 'timeline', note: '时间线'),
            ],
          ),
          onToggleTakePlayback: () {},
          onViewAssessment: (_) {},
          onFocus: () {},
          onSaveChunk: (h) async {
            saved.add(h.phrase);
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await openMoreMenu(tester);
    await tester.tap(find.text('Save all phrases'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(saved, ['too tight', 'timeline']);
  });

  testWidgets('more menu copy writes active text to clipboard', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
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
      _wrap(
        card(
          entry: _entry(),
          onToggleTakePlayback: () {},
          onViewAssessment: (_) {},
          onFocus: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await openMoreMenu(tester);
    await tester.tap(find.text('Copy expression'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(copied, 'The timeline is too tight.');
  });

  testWidgets('more menu save to library and download audio invoke callbacks', (
    tester,
  ) async {
    var savedToLibrary = 0;
    var downloaded = 0;
    await tester.pumpWidget(
      _wrap(
        card(
          entry: _entry(),
          onToggleTakePlayback: () {},
          onViewAssessment: (_) {},
          onFocus: () {},
          onSaveToLibrary: () async => savedToLibrary++,
          onDownloadAudio: () async => downloaded++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await openMoreMenu(tester);
    expect(find.text('Save to Library'), findsOneWidget);
    expect(find.text('Download audio'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Save to Library')).dy,
      lessThan(tester.getTopLeft(find.text('Delete')).dy),
    );
    expect(
      tester.getTopLeft(find.text('Download audio')).dy,
      lessThan(tester.getTopLeft(find.text('Delete')).dy),
    );

    await tester.tap(find.text('Save to Library'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(savedToLibrary, 1);

    await openMoreMenu(tester);
    await tester.tap(find.text('Download audio'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(downloaded, 1);
  });

  testWidgets(
    'multi-sentence taps seek in IPA mode while flagged word still opens assessment',
    (tester) async {
      final alignmentJson = jsonEncode([
        {
          'word': 'First',
          'startMs': 0,
          'endMs': 300,
          'phones': ['f', 'ɜː', 's', 't'],
        },
        {
          'word': 'one',
          'startMs': 300,
          'endMs': 600,
          'phones': ['w', 'ʌ', 'n'],
        },
        {
          'word': 'Second',
          'startMs': 1100,
          'endMs': 1500,
          'phones': ['s', 'ɛ', 'k', 'ə', 'n', 'd'],
        },
        {
          'word': 'part',
          'startMs': 1500,
          'endMs': 1900,
          'phones': ['p', 'ɑː', 't'],
        },
      ]);
      final assessmentJson = jsonEncode({
        'NBest': [
          {
            'PronunciationAssessment': {
              'PronScore': 80,
              'AccuracyScore': 82,
              'CompletenessScore': 100,
              'FluencyScore': 80,
            },
            'Words': [
              {
                'Word': 'First',
                'PronunciationAssessment': {
                  'AccuracyScore': 95,
                  'ErrorType': 'None',
                },
              },
              {
                'Word': 'one',
                'PronunciationAssessment': {
                  'AccuracyScore': 95,
                  'ErrorType': 'None',
                },
              },
              {
                'Word': 'Second',
                'PronunciationAssessment': {
                  'AccuracyScore': 50,
                  'ErrorType': 'Mispronunciation',
                },
              },
              {
                'Word': 'part',
                'PronunciationAssessment': {
                  'AccuracyScore': 95,
                  'ErrorType': 'None',
                },
              },
            ],
          },
        ],
      });
      final entry = CraftEntryModel(
        id: 'entry-multi',
        inputKind: CraftInputKind.text,
        inputMode: CraftInputMode.nativeOrMixed,
        sourceText: '第一句。第二句！',
        targetLanguage: 'en-US',
        naturalText: 'First one. Second part!',
        conciseText: '',
        formalText: '',
        alignmentJson: alignmentJson,
        bestPronunciationScore: 80,
        practiceCount: 1,
        lastAssessmentJson: assessmentJson,
        lastAssessmentVariant: CraftVariant.natural,
        createdAt: DateTime.utc(2026, 12, 20),
        updatedAt: DateTime.utc(2026, 12, 20),
      );
      final feedback = craftStoredMiniEchoFeedback(entry);
      final tappedOffsets = <Duration>[];
      int? tappedWordIdx;

      await tester.pumpWidget(
        _wrap(
          card(
            entry: entry,
            showIpa: true,
            feedback: feedback,
            onToggleTakePlayback: () {},
            onViewAssessment: (idx) => tappedWordIdx = idx,
            onTapSentence: tappedOffsets.add,
            onFocus: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('part!'));
      await tester.pumpAndSettle();
      expect(tappedOffsets, [const Duration(milliseconds: 1100)]);
      expect(tappedWordIdx, isNull);

      await tester.tap(find.text('Second'));
      await tester.pumpAndSettle();
      expect(tappedOffsets, [const Duration(milliseconds: 1100)]);
      expect(tappedWordIdx, 2);
    },
  );

  testWidgets(
    'multi-sentence non-IPA text attaches tap recognizers per sentence',
    (tester) async {
      final alignmentJson = jsonEncode([
        {'word': 'First', 'startMs': 0, 'endMs': 300},
        {'word': 'one', 'startMs': 300, 'endMs': 600},
        {'word': 'Second', 'startMs': 1100, 'endMs': 1500},
        {'word': 'part', 'startMs': 1500, 'endMs': 1900},
      ]);
      final entry = CraftEntryModel(
        id: 'entry-multi-plain',
        inputKind: CraftInputKind.text,
        inputMode: CraftInputMode.nativeOrMixed,
        sourceText: '第一句。第二句！',
        targetLanguage: 'en-US',
        naturalText: 'First one. Second part!',
        conciseText: '',
        formalText: '',
        alignmentJson: alignmentJson,
        createdAt: DateTime.utc(2026, 12, 20),
        updatedAt: DateTime.utc(2026, 12, 20),
      );
      final tappedOffsets = <Duration>[];

      await tester.pumpWidget(
        _wrap(
          card(
            entry: entry,
            showIpa: false,
            onToggleTakePlayback: () {},
            onViewAssessment: (_) {},
            onTapSentence: tappedOffsets.add,
            onFocus: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      final selectable = tester.widget<SelectableText>(
        find.byType(SelectableText),
      );
      final children = selectable.textSpan!.children!;
      final sentenceSpans = children
          .whereType<TextSpan>()
          .where((span) => span.recognizer != null)
          .toList();
      expect(sentenceSpans, hasLength(2));
      expect(sentenceSpans[0].text, 'First one.');
      expect(sentenceSpans[1].text, 'Second part!');
      (sentenceSpans[1].recognizer! as TapGestureRecognizer).onTap!();
      expect(tappedOffsets, [const Duration(milliseconds: 1100)]);
    },
  );

  testWidgets(
    'selecting 0.85x before play routes sentence taps to onTapSentenceSlow',
    (tester) async {
      final alignmentJson = jsonEncode([
        {'word': 'First', 'startMs': 0, 'endMs': 300},
        {'word': 'one', 'startMs': 300, 'endMs': 600},
        {'word': 'Second', 'startMs': 1100, 'endMs': 1500},
        {'word': 'part', 'startMs': 1500, 'endMs': 1900},
      ]);
      final entry = CraftEntryModel(
        id: 'entry-multi-slow',
        inputKind: CraftInputKind.text,
        inputMode: CraftInputMode.nativeOrMixed,
        sourceText: '第一句。第二句！',
        targetLanguage: 'en-US',
        naturalText: 'First one. Second part!',
        conciseText: '',
        formalText: '',
        alignmentJson: alignmentJson,
        createdAt: DateTime.utc(2026, 12, 20),
        updatedAt: DateTime.utc(2026, 12, 20),
      );
      final normalTaps = <Duration>[];
      final slowTaps = <Duration>[];

      await tester.pumpWidget(
        _wrap(
          card(
            entry: entry,
            showIpa: false,
            onToggleTakePlayback: () {},
            onViewAssessment: (_) {},
            onTapSentence: normalTaps.add,
            onTapSentenceSlow: slowTaps.add,
            onFocus: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('1.0×'));
      await tester.pumpAndSettle();

      final selectable = tester.widget<SelectableText>(
        find.byType(SelectableText),
      );
      final sentenceSpans = selectable.textSpan!.children!
          .whereType<TextSpan>()
          .where((span) => span.recognizer != null)
          .toList();
      (sentenceSpans[1].recognizer! as TapGestureRecognizer).onTap!();
      expect(normalTaps, isEmpty);
      expect(slowTaps, [const Duration(milliseconds: 1100)]);
    },
  );

  testWidgets(
    'exposed edit button opens upgraded dialog with waiver badge, raw transcript, and context chips',
    (tester) async {
      final now = DateTime.now().toUtc();
      final entry = CraftEntryModel(
        id: 'entry-edit',
        inputKind: CraftInputKind.voice,
        inputMode: CraftInputMode.nativeOrMixed,
        sourceText: '我想请个假',
        rawSourceText: '呃，那个，我想请个假',
        reRewriteWaiverAvailable: true,
        targetLanguage: 'en-US',
        naturalText: 'Could I take a day off?',
        conciseText: 'Can I take leave?',
        formalText: 'May I request leave?',
        createdAt: now,
        updatedAt: now,
      );
      String? savedText;
      String? savedNote;
      bool? savedIncludeNote;

      await tester.pumpWidget(
        _wrap(
          CraftEntryCard(
            entry: entry,
            isPlaying: false,
            playingSpeed: 1.0,
            isLoadingAudio: false,
            isRecordingEcho: false,
            isAssessingEcho: false,
            isDailyEchoFocused: false,
            isFocused: true,
            isPlayingTake: false,
            onPlay: () {},
            onPlaySlow: () {},
            onSelectVariant: (_) {},
            onToggleMiniEcho: () {},
            onToggleTakePlayback: () {},
            onViewAssessment: (_) {},
            onFocus: () {},
            onSaveChunk: (_) async => true,
            onEditSource:
                (text, {contextNote, includeContextNote = false}) async {
                  savedText = text;
                  savedNote = contextNote;
                  savedIncludeNote = includeContextNote;
                  return true;
                },
            onDelete: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('craft-edit-source-entry-edit')),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('craft-edit-waiver-badge')),
        findsOneWidget,
      );
      await tester.tap(find.text('View raw transcript'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('craft-edit-raw-preview')),
        findsOneWidget,
      );

      await tester.tap(find.text('More polite'));
      await tester.pump();
      await tester.tap(find.text('Re-craft'));
      await tester.pumpAndSettle();

      expect(savedText, '我想请个假');
      expect(savedNote, 'More polite');
      expect(savedIncludeNote, isTrue);
    },
  );

  testWidgets(
    '360px phone card with score, take, metrics, context note, and tip has zero overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final entry = _entry(
        takePath: '/tmp/take.wav',
        bestScore: 90,
        lastAssessmentJson: _sampleAssessmentJson(),
        highlights: const [CraftHighlight(phrase: 'too tight', note: '时间太紧')],
      ).copyWith(contextNote: 'Workplace', tip: 'Keep it friendly.');
      final feedback = craftStoredMiniEchoFeedback(entry);

      await tester.pumpWidget(
        _wrap(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: card(
              entry: entry,
              feedback: feedback,
              onToggleTakePlayback: () {},
              onViewAssessment: (_) {},
              onFocus: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('craft-context-note-entry-1')),
        findsOneWidget,
      );
      expect(find.text('Workplace'), findsOneWidget);
      expect(find.byIcon(EnjoyIcons.edit), findsNothing);
      expect(find.byIcon(EnjoyIcons.pencil), findsNothing);
    },
  );

  testWidgets(
    'resting focused card uses neutral line border and tip-only notes uses tip header',
    (tester) async {
      final entry = _entry().copyWith(tip: 'Prefer polite phrasing.');
      await tester.pumpWidget(
        _wrap(
          card(
            entry: entry,
            onToggleTakePlayback: () {},
            onViewAssessment: (_) {},
            onFocus: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      final ctx = tester.element(find.byType(CraftEntryCard));
      final t = EnjoyThemeTokens.of(ctx);
      final container = tester.widget<Container>(
        find
            .descendant(
              of: find.byType(CraftEntryCard),
              matching: find.byType(Container),
            )
            .first,
      );
      final shape =
          (container.decoration! as ShapeDecoration).shape
              as RoundedSuperellipseBorder;
      expect(shape.side.color, t.line);
      expect(find.text('Expression tip'), findsOneWidget);
      expect(find.text('Upgraded from your phrasing'), findsNothing);
      expect(find.byIcon(EnjoyIcons.lightbulb), findsOneWidget);
    },
  );

  testWidgets(
    'save all chunks toasts exact plural count for multiple phrases',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          scaffoldMessengerKey: appScaffoldMessengerKey,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: Scaffold(
            body: SingleChildScrollView(
              child: card(
                entry: _entry(
                  highlights: const [
                    CraftHighlight(phrase: 'too tight', note: '时间太紧'),
                    CraftHighlight(phrase: 'timeline', note: '时间线'),
                  ],
                ),
                onToggleTakePlayback: () {},
                onViewAssessment: (_) {},
                onFocus: () {},
                onSaveChunk: (_) async => true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await openMoreMenu(tester);
      await tester.tap(find.text('Save all phrases'));
      await tester.pumpAndSettle();
      expect(find.text('Saved 2 phrases to Vocabulary'), findsOneWidget);
    },
  );

  testWidgets('edit sheet surfaces inline rewrite error when submit fails', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        CraftEntryCard(
          entry: _entry(),
          isPlaying: false,
          playingSpeed: 1.0,
          isLoadingAudio: false,
          isRecordingEcho: false,
          isAssessingEcho: false,
          isDailyEchoFocused: false,
          isFocused: true,
          isPlayingTake: false,
          onPlay: () {},
          onPlaySlow: () {},
          onSelectVariant: (_) {},
          onToggleMiniEcho: () {},
          onToggleTakePlayback: () {},
          onViewAssessment: (_) {},
          onFocus: () {},
          onSaveChunk: (_) async => true,
          onEditSource: (_, {contextNote, includeContextNote = false}) async =>
              false,
          readEditFailure: () => const CraftTranslateFailure(),
          onDelete: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('craft-edit-source-entry-1')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('craft-edit-source-input')),
      '请把日程往后推两天',
    );
    await tester.pump();
    await tester.tap(find.text('Re-craft'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('craft-edit-inline-error')),
      findsOneWidget,
    );
  });
}
