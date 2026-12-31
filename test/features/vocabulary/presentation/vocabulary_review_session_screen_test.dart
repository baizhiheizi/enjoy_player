import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:drift/native.dart';
import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_logo.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_segmented_control.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/ai/application/ai_capability_providers.dart';
import 'package:enjoy_player/features/ai/domain/capabilities/dictionary_capability.dart';
import 'package:enjoy_player/features/ai/domain/models/dictionary_result.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/auth_required_callout.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_review_session.dart';
import 'package:enjoy_player/features/vocabulary/data/vocabulary_repository.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_session_selection.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_review_session_screen.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class _SignedIn extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(
    profile: UserProfile(id: 'test-user', email: 't@example.com', name: 'Test'),
  );
}

class _Dictionary implements DictionaryCapability {
  final refreshes = <bool?>[];

  @override
  Future<DictionaryResult> lookupDictionary({
    required String word,
    required String sourceLanguage,
    required String targetLanguage,
    bool? forceRefresh,
  }) async {
    refreshes.add(forceRefresh);
    return DictionaryResult(
      word: word,
      sourceLanguage: sourceLanguage,
      targetLanguage: targetLanguage,
      senses: forceRefresh == true
          ? const [DictionarySense(definition: 'a greeting')]
          : const [],
    );
  }
}

class _AuthSignedOutCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedOut();
}

class _FailingUndoRepository extends VocabularyRepository {
  _FailingUndoRepository(super.db);

  @override
  Future<VocabularyItem?> undoLatestReview(String itemId) async {
    throw StateError('undo failed');
  }
}

GoRouter _buildRouter() {
  return GoRouter(
    initialLocation: '/vocabulary/review',
    routes: [
      GoRoute(path: '/vocabulary', builder: (_, _) => const Text('vocabulary')),
      GoRoute(
        path: '/vocabulary/review',
        builder: (_, _) => const VocabularyReviewSessionScreen(),
      ),
    ],
  );
}

Widget _wrap({
  required ProviderContainer container,
  required GoRouter router,
  Locale? locale,
  ThemeData? theme,
}) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(
      routerConfig: router,
      locale: locale,
      theme: theme,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late ProviderContainer container;
  late GoRouter router;

  Future<void> seedWords(int count) async {
    final repo = VocabularyRepository(db);
    for (var i = 0; i < count; i++) {
      await repo.addWithContext(
        word: 'word$i',
        language: 'en',
        targetLanguage: 'zh',
        text: 'Context for word$i',
        sourceType: VocabularySourceType.video,
        sourceId: 'v$i',
        mediaLocator: MediaLocator(start: i * 1000, duration: 2000),
        now: DateTime.utc(2020, 1, 1).add(Duration(hours: i)),
      );
    }
  }

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        authCtrlProvider.overrideWith(_AuthSignedOutCtrl.new),
      ],
    );
    router = _buildRouter();
  });

  tearDown(() async {
    router.dispose();
    container.dispose();
    await db.close();
  });

  testWidgets('renders the inactive-session branch (no crash)', (tester) async {
    await tester.pumpWidget(_wrap(container: container, router: router));
    await tester.pumpAndSettle();

    expect(
      find.byType(VocabularyReviewSessionScreen).evaluate().isNotEmpty ||
          find.text('vocabulary').evaluate().isNotEmpty,
      isTrue,
    );
  });

  testWidgets('renders session header + flashcard when session is active', (
    tester,
  ) async {
    await seedWords(2);
    await container
        .read(vocabularyReviewSessionProvider.notifier)
        .start(
          const ReviewSelectionOptions(mode: VocabularyReviewMode.all),
          now: DateTime.utc(2030, 1, 1),
        );

    await tester.pumpWidget(_wrap(container: container, router: router));
    await tester.pumpAndSettle();

    expect(find.byType(VocabularyReviewSessionScreen), findsOneWidget);

    expect(find.byIcon(EnjoyIcons.close), findsOneWidget);
    expect(find.text("Don't Know"), findsNothing);
    expect(find.text('Show answer'), findsOneWidget);

    await tester.tap(find.text('Show answer'));
    await tester.pumpAndSettle();
    expect(find.text("Don't Know"), findsOneWidget);
    expect(find.text('Know'), findsOneWidget);
    expect(find.text('Know Well'), findsOneWidget);
    expect(find.text('1d'), findsWidgets);
  });

  testWidgets('renders the completed body when session is done', (
    tester,
  ) async {
    await seedWords(1);
    await container
        .read(vocabularyReviewSessionProvider.notifier)
        .start(
          const ReviewSelectionOptions(mode: VocabularyReviewMode.all),
          now: DateTime.utc(2030, 1, 1),
        );
    final session = container.read(vocabularyReviewSessionProvider.notifier);
    session.flip();
    await session.rate(VocabularyRating.know);

    await tester.pumpWidget(_wrap(container: container, router: router));
    await tester.pumpAndSettle();

    expect(find.byType(EnjoyLogoMark), findsOneWidget);
    expect(find.text('Review complete'), findsOneWidget);
  });

  testWidgets('close icon is tappable without crashing', (tester) async {
    await seedWords(1);
    await container
        .read(vocabularyReviewSessionProvider.notifier)
        .start(
          const ReviewSelectionOptions(mode: VocabularyReviewMode.all),
          now: DateTime.utc(2030, 1, 1),
        );

    await tester.pumpWidget(_wrap(container: container, router: router));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(EnjoyIcons.close));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'synced bare word loads once, retries empty senses and caches the result',
    (tester) async {
      final dictionary = _Dictionary();
      final repo = VocabularyRepository(db);
      final signedIn = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          vocabularyRepositoryProvider.overrideWithValue(repo),
          authCtrlProvider.overrideWith(_SignedIn.new),
          dictionaryCapabilityProvider.overrideWithValue(dictionary),
        ],
      );
      addTearDown(signedIn.dispose);
      final added = await repo.addWord(
        word: 'hello',
        language: 'en',
        targetLanguage: 'zh',
      );
      await repo.updateItemExplanation(
        itemId: added.item.id,
        explanation: '{}',
      );
      await signedIn.read(authCtrlProvider.future);
      await signedIn
          .read(vocabularyReviewSessionProvider.notifier)
          .start(const ReviewSelectionOptions(mode: VocabularyReviewMode.all));
      await tester.pumpWidget(_wrap(container: signedIn, router: router));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tap to flip'));
      await tester.pumpAndSettle();
      expect(dictionary.refreshes, [null]);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('a greeting'), findsOneWidget);
      expect(dictionary.refreshes, [null, true]);
      expect(
        (await repo.getItem(added.item.id))!.explanation,
        contains('a greeting'),
      );
    },
  );

  testWidgets('a pasted sentence restores context without media controls', (
    tester,
  ) async {
    await VocabularyRepository(db).addWord(
      word: 'hello',
      language: 'en',
      targetLanguage: 'zh',
      sentence: 'Hello there!',
    );
    await container
        .read(vocabularyReviewSessionProvider.notifier)
        .start(const ReviewSelectionOptions(mode: VocabularyReviewMode.all));
    await tester.pumpWidget(_wrap(container: container, router: router));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tap to flip'));
    await tester.pumpAndSettle();
    expect(find.text('Added manually'), findsOneWidget);
    expect(find.text('Dictionary'), findsOneWidget);
    expect(find.byIcon(EnjoyIcons.play), findsNothing);
  });

  testWidgets('a manually added word reviews without a context', (
    tester,
  ) async {
    await VocabularyRepository(db).addWord(
      word: 'Serendipity!',
      language: 'en-US',
      targetLanguage: 'zh-CN',
      now: DateTime.utc(2020, 1, 1),
    );
    await container
        .read(vocabularyReviewSessionProvider.notifier)
        .start(
          const ReviewSelectionOptions(mode: VocabularyReviewMode.due),
          now: DateTime.utc(2030, 1, 1),
        );

    await tester.pumpWidget(_wrap(container: container, router: router));
    await tester.pumpAndSettle();

    expect(find.text('serendipity'), findsOneWidget);
    expect(find.text('No context available'), findsNothing);
    expect(
      container.read(vocabularyReviewSessionProvider).currentPrimaryContext,
      isNull,
    );

    await tester.tap(find.text('Tap to flip'));
    await tester.pumpAndSettle();

    expect(find.byType(TabBar), findsNothing);
    expect(find.byType(EnjoySegmentedControl), findsNothing);
    expect(find.byType(AuthRequiredCallout), findsOneWidget);
    expect(find.text('No context available'), findsNothing);
    expect(find.byIcon(EnjoyIcons.play), findsNothing);

    await tester.tap(find.text('Know'));
    await tester.pumpAndSettle();

    expect(find.byType(EnjoyLogoMark), findsOneWidget);
    expect(find.text('Review complete'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    final item = await VocabularyRepository(
      db,
    ).getItem(container.read(vocabularyReviewSessionProvider).ratedStack.last);
    expect(item!.reviewsCount, 1);
    expect(item.contextsCount, 0);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('vocabulary'), findsOneWidget);
  });

  testWidgets('Escape exits session when practice sheet is closed', (
    tester,
  ) async {
    await seedWords(1);
    await container
        .read(vocabularyReviewSessionProvider.notifier)
        .start(
          const ReviewSelectionOptions(mode: VocabularyReviewMode.all),
          now: DateTime.utc(2030, 1, 1),
        );

    await tester.pumpWidget(_wrap(container: container, router: router));
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('vocabulary'), findsOneWidget);
  });

  for (final locale in [const Locale('ja'), const Locale('ko')]) {
    testWidgets(
      'desktop header with canUndo renders without overflow in ${locale.languageCode}',
      (tester) async {
        tester.view.physicalSize = const Size(1024, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await seedWords(2);
        await container
            .read(vocabularyReviewSessionProvider.notifier)
            .start(
              const ReviewSelectionOptions(mode: VocabularyReviewMode.all),
              now: DateTime.utc(2030, 1, 1),
            );
        container.read(vocabularyReviewSessionProvider.notifier).flip();
        await container
            .read(vocabularyReviewSessionProvider.notifier)
            .rate(VocabularyRating.know);

        await tester.pumpWidget(
          _wrap(
            container: container,
            router: router,
            locale: locale,
            theme: buildAppTheme(Brightness.light),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(container.read(vocabularyReviewSessionProvider).canUndo, isTrue);
      },
    );
  }

  testWidgets('failed undo preserves saved rating in completion breakdown', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await seedWords(2);
    final failingRepo = _FailingUndoRepository(db);
    final failingContainer = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        vocabularyRepositoryProvider.overrideWithValue(failingRepo),
        authCtrlProvider.overrideWith(_AuthSignedOutCtrl.new),
      ],
    );
    addTearDown(failingContainer.dispose);
    final localRouter = _buildRouter();
    addTearDown(localRouter.dispose);

    await failingContainer
        .read(vocabularyReviewSessionProvider.notifier)
        .start(
          const ReviewSelectionOptions(mode: VocabularyReviewMode.all),
          now: DateTime.utc(2030, 1, 1),
        );

    await tester.pumpWidget(
      _wrap(
        container: failingContainer,
        router: localRouter,
        theme: buildAppTheme(Brightness.light),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Show answer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Know'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      failingContainer.read(vocabularyReviewSessionProvider).ratedStack,
      hasLength(1),
    );

    await tester.tap(find.text('Show answer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Know Well'));
    await tester.pumpAndSettle();

    expect(find.text('Review complete'), findsOneWidget);
    expect(find.text('1'), findsNWidgets(2));
    expect(find.text('0'), findsOneWidget);
  });
}
