import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/features/today_five/domain/today_five_plan.dart';
import 'package:enjoy_player/features/today_five/presentation/today_five_blind_recall_view.dart';
import 'package:enjoy_player/features/today_five/presentation/today_five_session_views.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';

EnjoyThemeTokens _buildTokens() {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
  return EnjoyThemeTokens.build(scheme);
}

Widget _wrap(Widget child) {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
  return MaterialApp(
    theme: ThemeData(
      colorScheme: scheme,
      extensions: [EnjoyThemeTokens.build(scheme)],
    ),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

void main() {
  group('TodayFiveStepView', () {
    testWidgets(
      'speaking mode emits completed and skipped, and listen-only switch toggles mode and emits listened',
      (tester) async {
        final modes = <TodayFivePracticeMode>[];
        final outcomes = <TodayFiveOutcome>[];
        var closed = 0;

        Widget buildView(TodayFivePracticeMode mode) => _wrap(
          TodayFiveStepView(
            item: const TodayFiveItem(
              id: 'i1',
              slot: TodayFiveSlotKind.yesterday,
              text: 'Could you say that again?',
              secondaryText: '能再说一遍吗？',
              sourceLabel: 'Everyday phrase',
              score: 71.6,
            ),
            stepIndex: 0,
            totalSteps: 5,
            mode: mode,
            onModeChanged: modes.add,
            onOpenSource: () {},
            onRecordAndAdvance: outcomes.add,
            onClose: () => closed++,
          ),
        );

        final tokens = _buildTokens();
        await tester.pumpWidget(buildView(TodayFivePracticeMode.speaking));
        await tester.pumpAndSettle();

        expect(find.text('1 / 5'), findsOneWidget);
        expect(find.text('Yesterday'), findsOneWidget);
        expect(find.text('Previous score: 72'), findsOneWidget);
        expect(
          find.text('Say the line aloud once or twice, then continue.'),
          findsOneWidget,
        );
        expect(
          tester.widget<EnjoyCard>(find.byType(EnjoyCard)).color,
          tokens.paper,
        );

        await tester.tap(find.byKey(const ValueKey<String>('today-five-next')));
        await tester.tap(find.byKey(const ValueKey<String>('today-five-skip')));
        await tester.tap(
          find.byKey(const ValueKey<String>('today-five-listen-only')),
        );
        await tester.pump();

        expect(outcomes, [
          TodayFiveOutcome.completed,
          TodayFiveOutcome.skipped,
        ]);
        expect(modes, [TodayFivePracticeMode.listenOnly]);

        await tester.pumpWidget(buildView(TodayFivePracticeMode.listenOnly));
        await tester.pumpAndSettle();

        expect(
          tester.widget<EnjoyCard>(find.byType(EnjoyCard)).color,
          tokens.originalSoft,
        );
        expect(find.text('Listened · Next'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey<String>('today-five-next')));
        await tester.tap(
          find.byKey(const ValueKey<String>('today-five-listen-only')),
        );
        await tester.tap(find.byTooltip('Close'));
        await tester.pump();

        expect(outcomes.last, TodayFiveOutcome.listened);
        expect(modes.last, TodayFivePracticeMode.speaking);
        expect(closed, 1);
      },
    );

    testWidgets('styles struggle slot badge differently from other slots', (
      tester,
    ) async {
      final tokens = _buildTokens();
      for (final (slot, label, expectedBg, expectedFg) in [
        (
          TodayFiveSlotKind.struggle,
          'Needs work',
          tokens.youSoft,
          tokens.youInk,
        ),
        (
          TodayFiveSlotKind.yesterday,
          'Yesterday',
          tokens.brandSoft,
          tokens.brandInk,
        ),
        (TodayFiveSlotKind.fresh, 'New', tokens.brandSoft, tokens.brandInk),
        (
          TodayFiveSlotKind.sampleFallback,
          'Starter sample',
          tokens.brandSoft,
          tokens.brandInk,
        ),
      ]) {
        await tester.pumpWidget(
          _wrap(
            TodayFiveStepView(
              item: TodayFiveItem(
                id: slot.name,
                slot: slot,
                text: 'Line for ${slot.name}',
              ),
              stepIndex: 1,
              totalSteps: 3,
              mode: TodayFivePracticeMode.speaking,
              onModeChanged: (_) {},
              onOpenSource: () {},
              onRecordAndAdvance: (_) {},
              onClose: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        final textWidget = tester.widget<Text>(find.text(label));
        expect(textWidget.style?.color, expectedFg, reason: slot.name);
        final badge = tester.widget<Container>(
          find.ancestor(
            of: find.text(label),
            matching: find.byWidgetPredicate(
              (w) =>
                  w is Container &&
                  w.decoration is ShapeDecoration &&
                  (w.decoration! as ShapeDecoration).shape is StadiumBorder,
            ),
          ),
        );
        expect(
          (badge.decoration! as ShapeDecoration).color,
          expectedBg,
          reason: slot.name,
        );
      }
    });

    testWidgets(
      'renders matching open-source button labels for sample, craft, and player',
      (tester) async {
        var openCalls = 0;
        for (final (item, expectedLabel, expectedIcon) in [
          (
            const TodayFiveItem(
              id: 's1',
              slot: TodayFiveSlotKind.sampleFallback,
              text: 'Sample line',
              isSample: true,
            ),
            'Open sample clip',
            EnjoyIcons.playCircle,
          ),
          (
            const TodayFiveItem(
              id: 'c1',
              slot: TodayFiveSlotKind.yesterday,
              text: 'Craft line',
              craftEntryId: 'craft-1',
            ),
            'Open in Craft',
            EnjoyIcons.sparkle,
          ),
          (
            const TodayFiveItem(
              id: 'm1',
              slot: TodayFiveSlotKind.fresh,
              text: 'Media line',
              mediaId: 'media-1',
            ),
            'Open in player',
            EnjoyIcons.playCircle,
          ),
        ]) {
          await tester.pumpWidget(
            _wrap(
              TodayFiveStepView(
                item: item,
                stepIndex: 0,
                totalSteps: 1,
                mode: TodayFivePracticeMode.speaking,
                onModeChanged: (_) {},
                onOpenSource: () => openCalls++,
                onRecordAndAdvance: (_) {},
                onClose: () {},
              ),
            ),
          );
          await tester.pumpAndSettle();

          final buttonFinder = find.byKey(
            const ValueKey<String>('today-five-open-source'),
          );
          expect(find.text(expectedLabel), findsOneWidget);
          expect(
            find.descendant(
              of: buttonFinder,
              matching: find.byIcon(expectedIcon),
            ),
            findsOneWidget,
          );
          await tester.tap(buttonFinder);
          await tester.pump();
        }
        expect(openCalls, 3);

        await tester.pumpWidget(
          _wrap(
            TodayFiveStepView(
              item: const TodayFiveItem(
                id: 'plain',
                slot: TodayFiveSlotKind.fresh,
                text: 'No source line',
              ),
              stepIndex: 0,
              totalSteps: 1,
              mode: TodayFivePracticeMode.speaking,
              onModeChanged: (_) {},
              onOpenSource: () {},
              onRecordAndAdvance: (_) {},
              onClose: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('today-five-open-source')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'masked blind recall shows hint, mic unavailable copy, peek, record, and skip',
      (tester) async {
        var hints = 0;
        var peeks = 0;
        var records = 0;
        final outcomes = <TodayFiveOutcome>[];

        Widget buildMasked({
          bool hintUsed = false,
          bool isRecording = false,
          bool micUnavailable = false,
        }) => _wrap(
          TodayFiveStepView(
            item: const TodayFiveItem(
              id: 'b1',
              slot: TodayFiveSlotKind.yesterday,
              text: 'Let us push it back an hour.',
              secondaryText: '我们推迟一小时吧。',
              reusableChunk: 'push it back',
              blindRecallEligible: true,
            ),
            stepIndex: 0,
            totalSteps: 2,
            mode: TodayFivePracticeMode.speaking,
            isBlindActive: true,
            hintUsed: hintUsed,
            isRecording: isRecording,
            micUnavailable: micUnavailable,
            onModeChanged: (_) {},
            onOpenSource: () {},
            onRecordAndAdvance: outcomes.add,
            onClose: () {},
            onHint: () => hints++,
            onPeek: () => peeks++,
            onToggleRecord: () => records++,
          ),
        );

        await tester.pumpWidget(buildMasked());
        await tester.pumpAndSettle();

        expect(find.text('我们推迟一小时吧。'), findsOneWidget);
        expect(find.text('Let us push it back an hour.'), findsNothing);
        expect(find.byType(TodayFiveBlindRecallMask), findsOneWidget);
        expect(
          find.text('Say the expression from memory, then reveal to check.'),
          findsOneWidget,
        );
        expect(find.text('Record'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey<String>('today-five-blind-hint')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('today-five-blind-peek')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('today-five-blind-record')),
        );
        await tester.tap(find.byKey(const ValueKey<String>('today-five-skip')));
        await tester.pump();

        expect(hints, 1);
        expect(peeks, 1);
        expect(records, 1);
        expect(outcomes, [TodayFiveOutcome.skipped]);

        await tester.pumpWidget(
          buildMasked(hintUsed: true, isRecording: true, micUnavailable: true),
        );
        await tester.pumpAndSettle();

        expect(find.text('Chunk: push it back'), findsOneWidget);
        expect(find.text('Stop & reveal'), findsOneWidget);
        expect(
          find.text(
            'Microphone unavailable. Peek or switch to listen-only mode.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'revealed blind recall renders chunk pill, take play/stop button, and outcome bar',
      (tester) async {
        var playToggles = 0;
        var retries = 0;
        var remembered = 0;

        Widget buildRevealed({required bool isPlayingTake}) => _wrap(
          TodayFiveStepView(
            item: const TodayFiveItem(
              id: 'b2',
              slot: TodayFiveSlotKind.yesterday,
              text: 'Let us push it back an hour.',
              secondaryText: '我们推迟一小时吧。',
              reusableChunk: 'push it back',
              blindRecallEligible: true,
            ),
            stepIndex: 0,
            totalSteps: 2,
            mode: TodayFivePracticeMode.speaking,
            isBlindActive: true,
            isBlindRevealed: true,
            hasRecordedTake: true,
            isPlayingTake: isPlayingTake,
            onModeChanged: (_) {},
            onOpenSource: () {},
            onRecordAndAdvance: (_) {},
            onClose: () {},
            onTogglePlayTake: () => playToggles++,
            onRetry: () => retries++,
            onRemembered: () => remembered++,
          ),
        );

        await tester.pumpWidget(buildRevealed(isPlayingTake: false));
        await tester.pumpAndSettle();

        expect(find.text('Let us push it back an hour.'), findsOneWidget);
        expect(find.byType(TodayFiveBlindRecallMask), findsNothing);
        expect(find.byType(TodayFiveBlindRecallChunkPill), findsOneWidget);
        expect(find.text('Play take'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey<String>('today-five-blind-play-take')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('today-five-blind-retry')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('today-five-blind-remembered')),
        );
        await tester.pump();

        expect(playToggles, 1);
        expect(retries, 1);
        expect(remembered, 1);

        await tester.pumpWidget(buildRevealed(isPlayingTake: true));
        await tester.pumpAndSettle();

        expect(find.text('Stop take'), findsOneWidget);
      },
    );
  });

  group('TodayFiveSummaryView', () {
    testWidgets(
      'formats minutes+seconds and seconds-only, shows counts, and fires onDone',
      (tester) async {
        var doneCalls = 0;

        await tester.pumpWidget(
          _wrap(
            TodayFiveSummaryView(
              summary: const TodayFiveSummary(
                completedCount: 3,
                listenedCount: 2,
                skippedCount: 1,
                totalCount: 6,
                elapsedSeconds: 125,
                mode: TodayFivePracticeMode.speaking,
              ),
              onDone: () => doneCalls++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Finished in 2m 05s. Keep the streak going tomorrow.'),
          findsOneWidget,
        );
        expect(find.text('Spoken'), findsOneWidget);
        expect(find.text('Listened'), findsOneWidget);
        expect(find.text('Skipped'), findsOneWidget);
        expect(find.text('3'), findsOneWidget);
        expect(find.text('2'), findsOneWidget);
        expect(find.text('1'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey<String>('today-five-summary-done')),
        );
        await tester.pump();
        expect(doneCalls, 1);

        await tester.pumpWidget(
          _wrap(
            TodayFiveSummaryView(
              summary: const TodayFiveSummary(
                completedCount: 1,
                listenedCount: 0,
                skippedCount: 0,
                totalCount: 1,
                elapsedSeconds: 42,
                mode: TodayFivePracticeMode.listenOnly,
              ),
              onDone: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Finished in 42s. Keep the streak going tomorrow.'),
          findsOneWidget,
        );
      },
    );
  });
}
