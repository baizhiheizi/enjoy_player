import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_entry_card.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

CraftEntryModel _entry({String? takePath, double? bestScore}) =>
    CraftEntryModel(
      id: 'entry-1',
      inputKind: CraftInputKind.text,
      inputMode: CraftInputMode.nativeOrMixed,
      sourceText: '时间太紧了',
      targetLanguage: 'en-US',
      naturalText: 'The timeline is too tight.',
      conciseText: 'Too tight.',
      formalText: 'Our timeline is quite constrained.',
      bestPronunciationScore: bestScore,
      practiceCount: bestScore == null ? 0 : 3,
      lastTakePath: takePath,
      createdAt: DateTime.utc(2026, 12, 7, 9),
      updatedAt: DateTime.utc(2026, 12, 7, 9),
    );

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
    required VoidCallback onToggleTakePlayback,
    required VoidCallback onViewAssessment,
    required VoidCallback onFocus,
  }) => CraftEntryCard(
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
    onToggleTakePlayback: onToggleTakePlayback,
    onViewAssessment: onViewAssessment,
    onFocus: onFocus,
    onSaveChunk: (_) async => true,
    onEditSource: (_) async => true,
    onDelete: () {},
  );

  testWidgets('shows replay action only when a take is retained', (
    tester,
  ) async {
    var replayTaps = 0;
    await tester.pumpWidget(
      _wrap(
        card(
          entry: _entry(),
          onToggleTakePlayback: () => replayTaps++,
          onViewAssessment: () {},
          onFocus: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Play my recording'), findsNothing);

    await tester.pumpWidget(
      _wrap(
        card(
          entry: _entry(takePath: '/tmp/craft_echo_entry-1.wav'),
          onToggleTakePlayback: () => replayTaps++,
          onViewAssessment: () {},
          onFocus: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Play my recording'), findsOneWidget);

    await tester.tap(find.text('Play my recording'));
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
          onViewAssessment: () => assessmentTaps++,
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

  testWidgets('score badge opens the assessment and card tap focuses', (
    tester,
  ) async {
    var assessmentTaps = 0;
    var focusTaps = 0;
    await tester.pumpWidget(
      _wrap(
        card(
          entry: _entry(bestScore: 90),
          onToggleTakePlayback: () {},
          onViewAssessment: () => assessmentTaps++,
          onFocus: () => focusTaps++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('90%'));
    await tester.pumpAndSettle();
    expect(assessmentTaps, 1);

    await tester.tap(find.text('时间太紧了'));
    await tester.pumpAndSettle();
    expect(focusTaps, greaterThan(0));
  });
}
