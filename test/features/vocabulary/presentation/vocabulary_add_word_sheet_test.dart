import 'dart:async';

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_drag_handle.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/features/vocabulary/data/vocabulary_repository.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_add_word_sheet.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';

const _phone = Size(390, 844);
const _desktop = Size(1400, 1000);

final _field = find.byKey(const ValueKey('vocabulary-add-word-field'));
final _submit = find.widgetWithText(EnjoyButton, 'Add word');

class _PrefsCtrl extends AppPreferencesCtrl {
  _PrefsCtrl(this.prefs);

  final AppPreferencesState prefs;

  @override
  Future<AppPreferencesState> build() async => prefs;
}

class _FailingRepository extends VocabularyRepository {
  _FailingRepository(super.db);

  @override
  Future<AddVocabularyWordResult> addWord({
    required String word,
    required String language,
    required String targetLanguage,
    String? sentence,
    DateTime? now,
  }) async => throw StateError('disk full');
}

class _GatedRepository extends VocabularyRepository {
  _GatedRepository(super.db);

  final gate = Completer<void>();

  @override
  Future<AddVocabularyWordResult> addWord({
    required String word,
    required String language,
    required String targetLanguage,
    String? sentence,
    DateTime? now,
  }) async {
    await gate.future;
    return super.addWord(
      word: word,
      language: language,
      targetLanguage: targetLanguage,
      sentence: sentence,
      now: now,
    );
  }
}

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  Widget harness({
    AppPreferencesState prefs = AppPreferencesState.initial,
    VocabularyRepository? repository,
  }) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        appPreferencesCtrlProvider.overrideWith(() => _PrefsCtrl(prefs)),
        if (repository != null)
          vocabularyRepositoryProvider.overrideWithValue(repository),
      ],
      child: MaterialApp(
        theme: buildAppTheme(Brightness.light),
        scaffoldMessengerKey: appScaffoldMessengerKey,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: Builder(
              builder: (context) => TextButton(
                onPressed: () => showVocabularyAddWordSheet(context),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> setViewport(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> pumpFrames(WidgetTester tester, [int frames = 6]) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(find.text('Open'));
    await pumpFrames(tester);
  }

  bool submitEnabled(WidgetTester tester) =>
      tester.widget<EnjoyButton>(_submit).onPressed != null;

  Future<VocabularyItem?> onlyItem() async {
    final items = await VocabularyRepository(db).listAll();
    return items.length == 1 ? items.single : null;
  }

  testWidgets(
    'phone: opens as a sheet with an empty word and the profile pair',
    (tester) async {
      await setViewport(tester, _phone);
      await tester.pumpWidget(
        harness(
          prefs: const AppPreferencesState(
            locale: null,
            learningLanguage: 'ja-JP',
            nativeLanguage: 'en-US',
          ),
        ),
      );
      await openSheet(tester);

      expect(find.byType(SheetDragHandle), findsOneWidget);
      expect(find.byType(VocabularyAddWordSheet), findsOneWidget);
      expect(
        find.text('Add a word to review it later — no context needed.'),
        findsOneWidget,
      );
      expect(
        tester.widget<TextField>(_field).decoration?.hintText,
        'Type a word…',
      );
      expect(find.text('日本語'), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
      expect(submitEnabled(tester), isFalse);
      expect(find.widgetWithText(EnjoyButton, 'Cancel'), findsOneWidget);
    },
  );

  testWidgets('desktop: opens as a dialog without a drag handle', (
    tester,
  ) async {
    await setViewport(tester, _desktop);
    await tester.pumpWidget(harness());
    await openSheet(tester);

    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(SheetDragHandle), findsNothing);
    expect(find.byType(VocabularyAddWordSheet), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('中文'), findsOneWidget);
  });

  testWidgets('typing a word adds a context-less item and closes the sheet', (
    tester,
  ) async {
    await setViewport(tester, _phone);
    await tester.pumpWidget(harness());
    await openSheet(tester);

    await tester.enterText(_field, '  Serendipity! ');
    await tester.pump();
    expect(submitEnabled(tester), isTrue);

    await tester.tap(_submit);
    await pumpFrames(tester);

    final item = await onlyItem();
    expect(item, isNotNull);
    expect(item!.word, 'serendipity');
    expect(item.language, 'en-US');
    expect(item.targetLanguage, 'zh-CN');
    expect(item.contextsCount, 0);
    expect(await VocabularyRepository(db).getContextsForItem(item.id), isEmpty);
    expect(find.byType(VocabularyAddWordSheet), findsNothing);
    expect(find.text('Word added'), findsOneWidget);
  });

  testWidgets('phone: add a word with a pasted sentence', (tester) async {
    await setViewport(tester, _phone);
    await tester.pumpWidget(harness());
    await openSheet(tester);
    await tester.enterText(_field, 'hello');
    await tester.tap(find.text('Add sentence (optional)'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField).last).focusNode!.hasFocus,
      isTrue,
    );
    await tester.enterText(
      find.byKey(const ValueKey('vocabulary-add-sentence-field')),
      ' Hello there! ',
    );
    await tester.ensureVisible(_submit);
    await tester.tap(_submit);
    await pumpFrames(tester);
    final item = (await onlyItem())!;
    expect(item.contextsCount, 1);
    expect(
      (await VocabularyRepository(db).getContextsForItem(item.id)).single.text,
      'Hello there!',
    );
    expect(find.text('Word added'), findsOneWidget);
  });

  testWidgets('Enter submits the word', (tester) async {
    await setViewport(tester, _desktop);
    await tester.pumpWidget(harness());
    await openSheet(tester);

    await tester.enterText(_field, 'ephemeral');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await pumpFrames(tester);

    expect((await onlyItem())?.word, 'ephemeral');
  });

  testWidgets('input without letters or digits never submits', (tester) async {
    await setViewport(tester, _phone);
    await tester.pumpWidget(harness());
    await openSheet(tester);

    await tester.enterText(_field, ' !? — ');
    await tester.pump();
    expect(submitEnabled(tester), isFalse);

    await tester.tap(_submit, warnIfMissed: false);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await pumpFrames(tester);

    expect(await VocabularyRepository(db).listAll(), isEmpty);
    expect(find.byType(VocabularyAddWordSheet), findsOneWidget);
  });

  testWidgets('a word already in the book closes with the existing notice', (
    tester,
  ) async {
    await setViewport(tester, _phone);
    await VocabularyRepository(
      db,
    ).addWord(word: 'Serendipity', language: 'en-US', targetLanguage: 'zh-CN');
    await tester.pumpWidget(harness());
    await openSheet(tester);

    await tester.enterText(_field, 'SERENDIPITY');
    await tester.pump();
    await tester.tap(_submit);
    await pumpFrames(tester);

    expect(await VocabularyRepository(db).listAll(), hasLength(1));
    expect(find.byType(VocabularyAddWordSheet), findsNothing);
    expect(find.text('Already in Vocabulary'), findsOneWidget);
    expect(find.text('Word added'), findsNothing);
  });

  testWidgets('swapping the pair stores the flipped languages', (tester) async {
    await setViewport(tester, _phone);
    await tester.pumpWidget(harness());
    await openSheet(tester);

    await tester.tap(find.byTooltip('Swap languages'));
    await tester.pump();
    expect(find.text('中文'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);

    await tester.enterText(_field, '缘分');
    await tester.pump();
    await tester.tap(_submit);
    await pumpFrames(tester);

    final item = await onlyItem();
    expect(item, isNotNull);
    expect(item!.word, '缘分');
    expect(item.language, 'zh-CN');
    expect(item.targetLanguage, 'en-US');
  });

  testWidgets('Cancel closes the sheet without adding', (tester) async {
    await setViewport(tester, _phone);
    await tester.pumpWidget(harness());
    await openSheet(tester);

    await tester.enterText(_field, 'discarded');
    await tester.pump();
    await tester.tap(find.widgetWithText(EnjoyButton, 'Cancel'));
    await pumpFrames(tester);

    expect(find.byType(VocabularyAddWordSheet), findsNothing);
    expect(await VocabularyRepository(db).listAll(), isEmpty);
  });

  testWidgets('a failed save keeps the sheet open and reports the failure', (
    tester,
  ) async {
    await setViewport(tester, _phone);
    await tester.pumpWidget(harness(repository: _FailingRepository(db)));
    await openSheet(tester);

    await tester.enterText(_field, 'serendipity');
    await tester.pump();
    await tester.tap(_submit);
    await pumpFrames(tester);

    expect(find.byType(VocabularyAddWordSheet), findsOneWidget);
    expect(find.text('Could not add the word.'), findsOneWidget);
    expect(submitEnabled(tester), isTrue);
    expect(await VocabularyRepository(db).listAll(), isEmpty);
  });

  testWidgets('the sheet cannot be dismissed while the save is in flight', (
    tester,
  ) async {
    await setViewport(tester, _phone);
    final repo = _GatedRepository(db);
    addTearDown(() {
      if (!repo.gate.isCompleted) repo.gate.complete();
    });
    await tester.pumpWidget(harness(repository: repo));
    await openSheet(tester);

    await tester.enterText(_field, 'serendipity');
    await tester.pump();
    await tester.tap(_submit);
    await tester.pump();
    expect(find.widgetWithText(EnjoyButton, 'Adding…'), findsOneWidget);
    expect(
      tester
          .widget<PopScope>(
            find.descendant(
              of: find.byType(VocabularyAddWordSheet),
              matching: find.byType(PopScope),
            ),
          )
          .canPop,
      isFalse,
    );

    await tester.tapAt(const Offset(5, 200));
    await pumpFrames(tester);
    expect(find.byType(VocabularyAddWordSheet), findsOneWidget);

    repo.gate.complete();
    await pumpFrames(tester);

    expect(find.byType(VocabularyAddWordSheet), findsNothing);
    expect((await onlyItem())?.word, 'serendipity');
    expect(find.text('Word added'), findsOneWidget);
  });

  testWidgets('a save landing after a fling-away never pops the screen', (
    tester,
  ) async {
    await setViewport(tester, _phone);
    final repo = _GatedRepository(db);
    addTearDown(() {
      if (!repo.gate.isCompleted) repo.gate.complete();
    });
    await tester.pumpWidget(harness(repository: repo));
    await openSheet(tester);

    await tester.enterText(_field, 'serendipity');
    await tester.pump();
    await tester.tap(_submit);
    await tester.pump();

    await tester.fling(
      find.text('Add a word to review it later — no context needed.'),
      const Offset(0, 400),
      4000,
    );
    await pumpFrames(tester);
    expect(find.byType(VocabularyAddWordSheet), findsNothing);
    expect(find.text('Open'), findsOneWidget);

    repo.gate.complete();
    await pumpFrames(tester);

    expect(find.text('Open'), findsOneWidget);
    expect(find.byType(VocabularyAddWordSheet), findsNothing);
    expect(find.text('Word added'), findsNothing);
    expect((await onlyItem())?.word, 'serendipity');
  });

  testWidgets(
    'a save landing under the language picker never pops the screen',
    (tester) async {
      await setViewport(tester, _phone);
      final repo = _GatedRepository(db);
      addTearDown(() {
        if (!repo.gate.isCompleted) repo.gate.complete();
      });
      await tester.pumpWidget(harness(repository: repo));
      await openSheet(tester);

      await tester.enterText(_field, 'serendipity');
      await tester.pump();
      await tester.tap(_submit);
      await tester.pump();

      await tester.tap(find.text('English').first);
      await pumpFrames(tester);

      final sheetContext = tester.element(find.byType(VocabularyAddWordSheet));
      expect(ModalRoute.of(sheetContext)!.isCurrent, isFalse);

      repo.gate.complete();
      await tester.pump();
      await pumpFrames(tester);

      expect(find.byType(VocabularyAddWordSheet), findsOneWidget);
      expect(find.text('Open'), findsOneWidget);
      expect(find.text('Word added'), findsOneWidget);
      expect(find.text('Choose source language'), findsOneWidget);
      expect((await onlyItem())?.word, 'serendipity');

      await tester.tap(find.text('Deutsch').last);
      await pumpFrames(tester);

      expect(find.text('Choose source language'), findsNothing);
      expect(find.text('Deutsch'), findsOneWidget);
      expect(find.byType(VocabularyAddWordSheet), findsOneWidget);
      expect(find.text('Open'), findsOneWidget);
      expect(find.text('serendipity'), findsOneWidget);
    },
  );
}
