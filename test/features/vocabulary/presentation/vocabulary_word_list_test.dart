import 'dart:async';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/features/vocabulary/data/vocabulary_repository.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_screen.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_word_detail_sheet.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  Widget harness() {
    return ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: MaterialApp(
        theme: buildAppTheme(Brightness.light),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const VocabularyScreen(),
      ),
    );
  }

  Future<void> pumpScreen(WidgetTester tester) async {
    await tester.pumpWidget(harness());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  Future<void> disposeHarness(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('a word row carries its context, status, language, delete', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = VocabularyRepository(db);
    await repo.addWithContext(
      word: 'relic',
      language: 'en-US',
      targetLanguage: 'zh',
      text: 'an ancient relic',
      sourceType: VocabularySourceType.video,
      sourceId: 'v1',
      mediaLocator: const MediaLocator(start: 0, duration: 1000),
    );

    await pumpScreen(tester);

    expect(find.text('relic'), findsOneWidget);
    expect(find.text('an ancient relic'), findsOneWidget);
    expect(find.text('New'), findsWidgets);
    expect(find.text('EN'), findsOneWidget);
    expect(find.byTooltip('Delete'), findsOneWidget);
    expect(find.text('Status: All'), findsOneWidget);
    expect(find.text('Language: All'), findsOneWidget);

    await tester.tap(find.text('Status: All'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.text('Mastered').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('relic'), findsNothing);
    expect(find.text('No matching words'), findsOneWidget);
    expect(find.text('Clear filters'), findsOneWidget);

    await tester.ensureVisible(find.text('Clear filters'));
    await tester.pump();
    await tester.tap(find.text('Clear filters'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('relic'), findsOneWidget);

    await tester.tap(find.text('relic'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(VocabularyWordDetailSheet), findsOneWidget);

    final deleteIcon = tester.widget<Icon>(
      find.descendant(
        of: find.byType(VocabularyWordDetailSheet),
        matching: find.byIcon(EnjoyIcons.delete),
      ),
    );
    final deleteText = tester.widget<Text>(
      find.descendant(
        of: find.byType(VocabularyWordDetailSheet),
        matching: find.text('Delete'),
      ),
    );
    final tokens = EnjoyThemeTokens.of(
      tester.element(find.byType(VocabularyWordDetailSheet)),
    );
    expect(deleteIcon.color, tokens.danger);
    expect(deleteText.style?.color, tokens.danger);

    await disposeHarness(tester);
  });

  testWidgets('phone search clear button uses 44x44 EnjoyIconButton', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final repo = VocabularyRepository(db);
    await repo.addWithContext(
      word: 'relic',
      language: 'en-US',
      targetLanguage: 'zh',
      text: 'an ancient relic',
      sourceType: VocabularySourceType.video,
      sourceId: 'v1',
      mediaLocator: const MediaLocator(start: 0, duration: 1000),
    );
    await pumpScreen(tester);

    await tester.enterText(find.byType(TextField), 'rel');
    await tester.pump();

    final clearFinder = find.ancestor(
      of: find.byIcon(EnjoyIcons.close),
      matching: find.byType(EnjoyIconButton),
    );
    expect(clearFinder, findsOneWidget);
    final size = tester.getSize(clearFinder);
    expect(size.width, 44);
    expect(size.height, 44);

    await tester.tap(clearFinder);
    await tester.pump();
    expect(find.text('relic'), findsOneWidget);

    await disposeHarness(tester);
  });

  testWidgets(
    'dismissing detail sheet during in-flight delete does not pop underlying route',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final delayedRepo = _DelayedDeleteRepository(db);
      final added = await delayedRepo.addWithContext(
        word: 'relic',
        language: 'en-US',
        targetLanguage: 'zh',
        text: 'an ancient relic',
        sourceType: VocabularySourceType.video,
        sourceId: 'v1',
        mediaLocator: const MediaLocator(start: 0, duration: 1000),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            vocabularyRepositoryProvider.overrideWithValue(delayedRepo),
          ],
          child: MaterialApp(
            theme: buildAppTheme(Brightness.light),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (rootCtx) => Scaffold(
                body: Center(
                  child: EnjoyButton.primary(
                    onPressed: () => Navigator.of(rootCtx).push(
                      MaterialPageRoute<void>(
                        builder: (pageCtx) => Scaffold(
                          body: Column(
                            children: [
                              const Text('underlying-page'),
                              EnjoyButton.secondary(
                                onPressed: () => showVocabularyWordDetailSheet(
                                  pageCtx,
                                  item: added.item,
                                ),
                                child: const Text('open-detail'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    child: const Text('root-page'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('root-page'));
      await tester.pumpAndSettle();
      expect(find.text('underlying-page'), findsOneWidget);

      await tester.tap(find.text('open-detail'));
      await tester.pumpAndSettle();
      expect(find.byType(VocabularyWordDetailSheet), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(VocabularyWordDetailSheet),
          matching: find.text('Pronounce'),
        ),
        findsNothing,
      );
      final sheetTokens = EnjoyThemeTokens.of(
        tester.element(find.byType(VocabularyWordDetailSheet)),
      );
      final deleteControl = find
          .ancestor(
            of: find.descendant(
              of: find.byType(VocabularyWordDetailSheet),
              matching: find.text('Delete'),
            ),
            matching: find.byType(ConstrainedBox),
          )
          .first;
      final doneControl = find.ancestor(
        of: find.descendant(
          of: find.byType(VocabularyWordDetailSheet),
          matching: find.text('Done'),
        ),
        matching: find.byType(EnjoyButton),
      );
      expect(tester.getSize(deleteControl).height, sheetTokens.controlHeight);
      expect(tester.getSize(doneControl).height, sheetTokens.controlHeight);

      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete').last);
      await tester.pump();
      await delayedRepo.deleteStarted.future;
      await tester.pump();

      final doneBtn = tester.widget<EnjoyButton>(
        find.ancestor(
          of: find.text('Done'),
          matching: find.byType(EnjoyButton),
        ),
      );
      expect(doneBtn.onPressed, isNull);

      final closeBtn = tester.widget<EnjoyIconButton>(
        find.ancestor(
          of: find.byIcon(EnjoyIcons.close),
          matching: find.byType(EnjoyIconButton),
        ),
      );
      expect(closeBtn.onPressed, isNull);

      Navigator.of(tester.element(find.byType(VocabularyWordDetailSheet)))
          .pop();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(VocabularyWordDetailSheet), findsOneWidget);

      delayedRepo.deleteCompleter.complete();
      await tester.pumpAndSettle();

      expect(find.byType(VocabularyWordDetailSheet), findsNothing);
      expect(find.text('underlying-page'), findsOneWidget);
      expect(find.text('root-page'), findsNothing);

      await disposeHarness(tester);
    },
  );
}

class _DelayedDeleteRepository extends VocabularyRepository {
  _DelayedDeleteRepository(super.db);

  final Completer<void> deleteStarted = Completer<void>();
  final Completer<void> deleteCompleter = Completer<void>();

  @override
  Future<void> deleteItem(String id) async {
    if (!deleteStarted.isCompleted) deleteStarted.complete();
    await deleteCompleter.future;
    await super.deleteItem(id);
  }
}
