import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/widgets/empty_state.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_avatar.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/error_state.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/audio_api.dart';
import 'package:enjoy_player/data/api/services/recording_api.dart';
import 'package:enjoy_player/data/api/services/video_api.dart';
import 'package:enjoy_player/data/api/services/vocabulary_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/sync/application/sync_engine.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/sync/data/sync_download_service.dart';
import 'package:enjoy_player/features/sync/data/sync_queue_repository.dart';
import 'package:enjoy_player/features/sync/data/sync_upload_service.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/features/vocabulary/data/vocabulary_repository.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_add_word_sheet.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_screen.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

const _profile = UserProfile(id: 'u1', email: 'a@b.com', name: 'Test');

class _SignedInAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(profile: _profile);
}

class _SignedOutAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedOut();
}

class _FakeSyncEngine extends SyncEngine {
  _FakeSyncEngine(AppDatabase db)
    : super(
        db: db,
        queue: SyncQueueRepository(db),
        upload: SyncUploadService(
          db: db,
          audioApi: AudioApi(_idleClient()),
          videoApi: VideoApi(_idleClient()),
          recordingApi: RecordingApi(_idleClient()),
          vocabularyApi: VocabularyApi(_idleClient()),
        ),
        download: SyncDownloadService(
          db: db,
          vocabularyApi: VocabularyApi(_idleClient()),
        ),
      );

  static ApiClient _idleClient() => ApiClient(
    httpClient: MockClient((request) async => http.Response('[]', 200)),
    getBaseUrl: () async => 'https://enjoy.example.com',
    getAccessToken: () async => 'tok',
  );

  int pullCalls = 0;
  SyncResult pullResult = const SyncResult(success: true, synced: 0, failed: 0);

  @override
  Future<SyncResult> pullVocabulary() async {
    pullCalls++;
    return pullResult;
  }

  @override
  Future<SyncResult> fullSync(SyncOptions options) async =>
      const SyncResult(success: true, synced: 0, failed: 0);
}

void main() {
  late AppDatabase db;
  late _FakeSyncEngine engine;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
    engine = _FakeSyncEngine(db);
  });

  tearDown(() async {
    await db.close();
  });

  Widget harness({required bool signedIn}) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        authCtrlProvider.overrideWith(
          signedIn ? _SignedInAuthCtrl.new : _SignedOutAuthCtrl.new,
        ),
        syncEngineProvider.overrideWith((ref) => engine),
      ],
      child: MaterialApp(
        theme: buildAppTheme(Brightness.light),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Consumer(
          builder: (context, ref, _) {
            ref.watch(authCtrlProvider);
            return const VocabularyScreen();
          },
        ),
      ),
    );
  }

  Future<void> pumpScreen(WidgetTester tester, {bool signedIn = false}) async {
    await tester.pumpWidget(harness(signedIn: signedIn));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  Future<void> disposeHarness(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
  }

  Future<void> pullToRefresh(WidgetTester tester) async {
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(CustomScrollView)),
    );
    await gesture.moveBy(const Offset(0, 300));
    await gesture.moveBy(const Offset(0, 150));
    await tester.pump();
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> addWord(
    String word, {
    required DateTime nextReviewAt,
    String? contextText,
  }) async {
    final repo = VocabularyRepository(db);
    final created = await repo.addWithContext(
      word: word,
      language: 'en',
      targetLanguage: 'zh',
      text: contextText ?? 'Context for $word',
      sourceType: VocabularySourceType.video,
      sourceId: 'v1',
      mediaLocator: const MediaLocator(start: 0, duration: 1000),
    );
    await (db.update(db.vocabularyItems)
          ..where((t) => t.id.equals(created.item.id)))
        .write(VocabularyItemsCompanion(nextReviewAt: Value(nextReviewAt)));
  }

  Future<void> addHello(DateTime nextReviewAt) async {
    await addWord(
      'hello',
      nextReviewAt: nextReviewAt,
      contextText: 'Hello world',
    );
  }

  final addWordButtons = find.widgetWithText(EnjoyButton, 'Add word');
  final sheetSubmit = find.descendant(
    of: find.byType(VocabularyAddWordSheet),
    matching: find.widgetWithText(EnjoyButton, 'Add word'),
  );

  Future<void> pumpFrame(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> submitWord(WidgetTester tester, String word) async {
    await tester.enterText(
      find.byKey(const ValueKey('vocabulary-add-word-field')),
      word,
    );
    await tester.pump();
    await tester.tap(sheetSubmit);
    await pumpFrame(tester);
    await pumpFrame(tester);
  }

  testWidgets('empty book shows the no-words state under the header', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpScreen(tester);

    expect(find.text('YOUR WORD BOOK'), findsOneWidget);
    expect(find.text('Vocabulary'), findsOneWidget);
    expect(find.text('No words yet'), findsOneWidget);
    expect(find.text('All Words'), findsNothing);

    await disposeHarness(tester);
  });

  testWidgets('a due word shows the due card, status card and Review action', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await addHello(DateTime.utc(2000));
    await pumpScreen(tester);

    expect(
      find.textContaining('due today', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Review 1 due'), findsOneWidget);
    expect(find.text('by status'), findsOneWidget);
    expect(find.text('hello'), findsOneWidget);
    expect(find.text('Hello world'), findsOneWidget);

    await tester.tap(find.text('Review'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('1 word is waiting'), findsOneWidget);
    expect(find.text('Custom review'), findsOneWidget);

    await disposeHarness(tester);
  });

  testWidgets('the due card previews five due words and counts the rest', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (var i = 0; i < 7; i++) {
      await addWord('word$i', nextReviewAt: DateTime.utc(2000));
    }
    await pumpScreen(tester);

    await tester.tap(find.text('Review'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('7 words are waiting'), findsOneWidget);
    for (var i = 0; i < 5; i++) {
      expect(find.text('word$i'), findsOneWidget);
    }
    expect(find.text('word5'), findsNothing);
    expect(find.text('word6'), findsNothing);
    expect(find.text('+2'), findsOneWidget);

    await disposeHarness(tester);
  });

  testWidgets('nothing due drops the Review action and says so', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await addHello(DateTime.utc(2099));
    await pumpScreen(tester);

    expect(find.textContaining('Review 0'), findsNothing);

    await tester.tap(find.text('Review'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(
      find.textContaining('All caught up', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Nothing due right now'), findsWidgets);
    expect(find.text('Custom review'), findsOneWidget);

    await disposeHarness(tester);
  });

  testWidgets('pull to refresh triggers a vocabulary pull when signed in', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpScreen(tester, signedIn: true);

    expect(find.byTooltip('Refresh'), findsNothing);

    await pullToRefresh(tester);
    expect(engine.pullCalls, 1);

    await disposeHarness(tester);
  });

  testWidgets('pull to refresh is a silent no-op when signed out', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpScreen(tester, signedIn: false);

    await pullToRefresh(tester);
    expect(engine.pullCalls, 0);

    await disposeHarness(tester);
  });

  testWidgets('failed pull surfaces the sync issues notice', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    engine.pullResult = const SyncResult(success: false, synced: 0, failed: 2);
    await pumpScreen(tester, signedIn: true);

    await pullToRefresh(tester);
    expect(engine.pullCalls, 1);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('2 failed'), findsOneWidget);

    await disposeHarness(tester);
  });

  testWidgets('desktop header refresh button triggers the vocabulary pull', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpScreen(tester, signedIn: true);

    final refreshButton = find.byTooltip('Refresh');
    expect(refreshButton, findsOneWidget);
    await tester.tap(refreshButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(seconds: 1));
    expect(engine.pullCalls, 1);

    debugDefaultTargetPlatformOverride = null;
    await disposeHarness(tester);
  });

  testWidgets('desktop puts Add word beside the page title', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await addHello(DateTime.utc(2099));
    await pumpScreen(tester);

    expect(addWordButtons, findsOneWidget);
    expect(
      tester.getTopLeft(addWordButtons).dy,
      greaterThan(tester.getBottomLeft(find.text('YOUR WORD BOOK')).dy),
    );
    expect(
      tester.getTopLeft(addWordButtons).dx,
      greaterThan(tester.getTopRight(find.text('Vocabulary')).dx),
    );
    expect(find.text('Export to Anki'), findsOneWidget);
    expect(find.byType(EnjoyTierBadge), findsOneWidget);
    expect(
      tester.getTopLeft(addWordButtons).dx,
      lessThan(tester.getTopLeft(find.text('Export to Anki')).dx),
    );
    expect(
      tester.widget<EnjoyButton>(addWordButtons).size,
      EnjoyButtonSize.medium,
    );

    await disposeHarness(tester);
  });

  testWidgets(
    'phone exposes compact Add, overflow Anki/Sync, and concise due CTA',
    (tester) async {
      tester.view.physicalSize = const Size(360, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await addHello(DateTime.utc(2000));
      await pumpScreen(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('Review 1 due'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('vocabulary-mobile-add')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('vocabulary-mobile-more')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('vocabulary-mobile-more')));
      await pumpFrame(tester);
      expect(find.text('Export to Anki'), findsOneWidget);
      expect(find.text('Refresh'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await pumpFrame(tester);

      await tester.tap(find.byKey(const ValueKey('vocabulary-mobile-add')));
      await pumpFrame(tester);
      expect(find.byType(VocabularyAddWordSheet), findsOneWidget);
      expect(find.byType(BottomSheet), findsOneWidget);

      await disposeHarness(tester);
    },
  );

  testWidgets(
    'initial stream error renders ErrorState instead of empty state',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            vocabularyItemsProvider.overrideWith(
              (ref) =>
                  Stream<List<VocabularyItem>>.error(StateError('db error')),
            ),
            authCtrlProvider.overrideWith(_SignedOutAuthCtrl.new),
          ],
          child: MaterialApp(
            theme: buildAppTheme(Brightness.light),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const VocabularyScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(ErrorState), findsOneWidget);
      expect(find.text('No words yet'), findsNothing);
      expect(find.text('Retry'), findsOneWidget);

      await disposeHarness(tester);
    },
  );

  testWidgets(
    'medium 720px desktop header wraps actions cleanly without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(720, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await addHello(DateTime.utc(2000));
      await pumpScreen(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('Review 1 due'), findsOneWidget);
      expect(find.text('Add word'), findsOneWidget);
      expect(find.text('Export to Anki'), findsOneWidget);

      await disposeHarness(tester);
    },
  );

  testWidgets('pushed phone route renders back button above header', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await addHello(DateTime.utc(2099));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          authCtrlProvider.overrideWith(_SignedOutAuthCtrl.new),
          syncEngineProvider.overrideWith((ref) => engine),
        ],
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: EnjoyButton.brand(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const VocabularyScreen(),
                    ),
                  ),
                  child: const Text('Open vocab'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open vocab'));
    await pumpFrame(tester);

    expect(
      find.byKey(const ValueKey('vocabulary-back-button')),
      findsOneWidget,
    );
    expect(find.byIcon(EnjoyIcons.back), findsOneWidget);

    await disposeHarness(tester);
  });

  testWidgets(
    '360px zh-CN phone layout renders header and 2x2 stats without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await addHello(DateTime.utc(2000));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            authCtrlProvider.overrideWith(_SignedOutAuthCtrl.new),
            syncEngineProvider.overrideWith((ref) => engine),
          ],
          child: MaterialApp(
            theme: buildAppTheme(Brightness.light),
            locale: const Locale('zh', 'CN'),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const VocabularyScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('vocabulary-mobile-add')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('vocabulary-mobile-more')),
        findsOneWidget,
      );

      await disposeHarness(tester);
    },
  );

  for (final locale in [const Locale('en'), const Locale('ko')]) {
    testWidgets(
      '360px phone header renders uncrushed title and separate due CTA in ${locale.languageCode}',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        for (var i = 0; i < 24; i++) {
          await addWord('due$i', nextReviewAt: DateTime.utc(2000));
        }

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              authCtrlProvider.overrideWith(_SignedOutAuthCtrl.new),
              syncEngineProvider.overrideWith((ref) => engine),
            ],
            child: MaterialApp(
              theme: buildAppTheme(Brightness.light),
              locale: locale,
              localizationsDelegates: appLocalizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const VocabularyScreen(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(tester.takeException(), isNull);
        final addRect = tester.getRect(
          find.byKey(const ValueKey('vocabulary-mobile-add')),
        );
        final moreRect = tester.getRect(
          find.byKey(const ValueKey('vocabulary-mobile-more')),
        );
        expect(addRect.width, 44);
        expect(addRect.height, 44);
        expect(moreRect.width, 44);
        expect(moreRect.height, 44);

        final dueButton = find.byKey(
          const ValueKey('vocabulary-mobile-review-due'),
        );
        expect(dueButton, findsOneWidget);
        expect(tester.getTopLeft(dueButton).dy, greaterThan(addRect.bottom));

        final reviewTabLabel = locale.languageCode == 'ko' ? '복습' : 'Review';
        await tester.tap(find.text(reviewTabLabel));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(dueButton, findsNothing);
        expect(
          tester
              .widgetList<EnjoyButton>(find.byType(EnjoyButton))
              .where((b) => b.variant == EnjoyButtonVariant.brand),
          hasLength(1),
        );

        await disposeHarness(tester);
      },
    );
  }

  testWidgets(
    'the empty book offers Add word and the first word lands in the list',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpScreen(tester);

      expect(find.text('No words yet'), findsOneWidget);
      expect(addWordButtons, findsNWidgets(2));
      expect(
        tester
            .widgetList<EnjoyButton>(addWordButtons)
            .where((b) => b.variant == EnjoyButtonVariant.brand),
        hasLength(1),
      );

      await tester.tap(
        find.descendant(of: find.byType(EmptyState), matching: addWordButtons),
      );
      await pumpFrame(tester);
      expect(find.byType(VocabularyAddWordSheet), findsOneWidget);
      expect(find.byType(Dialog), findsOneWidget);

      await submitWord(tester, 'serendipity');

      expect(find.byType(VocabularyAddWordSheet), findsNothing);
      expect(find.text('No words yet'), findsNothing);
      expect(find.text('serendipity'), findsOneWidget);
      expect(find.text('Word added'), findsOneWidget);
      final items = await VocabularyRepository(db).listAll();
      expect(items.single.contextsCount, 0);
      expect(items.single.language, 'en-US');
      expect(items.single.targetLanguage, 'zh-CN');

      await disposeHarness(tester);
    },
  );

  testWidgets('adding a word that is already in the book leaves one row', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await VocabularyRepository(db).addWithContext(
      word: 'hello',
      language: 'en-US',
      targetLanguage: 'zh-CN',
      text: 'Hello world',
      sourceType: VocabularySourceType.video,
      sourceId: 'v1',
      mediaLocator: const MediaLocator(start: 0, duration: 1000),
    );
    await pumpScreen(tester);
    expect(find.text('hello'), findsOneWidget);

    await tester.tap(addWordButtons);
    await pumpFrame(tester);
    await submitWord(tester, 'HELLO!');

    expect(find.text('hello'), findsOneWidget);
    expect(find.text('Hello world'), findsOneWidget);
    expect(find.text('Already in Vocabulary'), findsOneWidget);
    expect(await VocabularyRepository(db).listAll(), hasLength(1));

    await disposeHarness(tester);
  });
}
