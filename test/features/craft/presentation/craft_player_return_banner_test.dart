import 'package:drift/native.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/domain/craft_route.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_controller.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/presentation/craft_screen.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_day_grouped_feed.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_player_return_banner.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../fakes/fakes.dart';

class _SignedInAuth extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(
    profile: UserProfile(id: 'u1', email: 'u1@example.com', name: 'U1'),
  );
}

class _LongTextCraftController extends CraftEntriesController {
  int _submitCalls = 0;

  int submitCalls() => _submitCalls;

  @override
  CraftEntriesState build() => const CraftEntriesState();

  @override
  Future<String?> submitText(String rawText) async {
    _submitCalls++;
    return 'crafted-media-99';
  }

  @override
  Future<String?> saveEntryToLibrary(CraftEntryModel entry) async =>
      'saved-media-42';

  @override
  Future<void> stopAllPlayback() async {}

  @override
  Future<void> cancelActiveCapture() async {}
}

void main() {
  testWidgets(
    'CraftPlayerReturnBanner renders borrowed line and invokes callbacks',
    (tester) async {
      var returned = false;
      String? usedQuote;
      final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            colorScheme: scheme,
            extensions: [EnjoyThemeTokens.build(scheme)],
          ),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: CraftPlayerReturnBanner(
              returnContext: const CraftReturnContext(
                mediaId: 'm1',
                positionSec: 10.5,
                lineIndex: 1,
                quoteText: "I'm running a bit behind, so let's keep it quick.",
              ),
              onReturnToPlayer: () => returned = true,
              onUseQuote: (quote) => usedQuote = quote,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('From player · Line 2'), findsOneWidget);
      expect(
        find.text('“I\'m running a bit behind, so let\'s keep it quick.”'),
        findsOneWidget,
      );

      await tester.tap(find.text('Use this line'));
      expect(usedQuote, "I'm running a bit behind, so let's keep it quick.");

      await tester.tap(find.text('Back to player'));
      expect(returned, isTrue);
    },
  );

  testWidgets(
    'submitting long text in contextual Craft keeps return route intact',
    (tester) async {
      final spy = _LongTextCraftController();
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final router = GoRouter(
        initialLocation: '/player/orig-media/craft?pos=12.5&line=1',
        routes: [
          GoRoute(
            path: '/player/:mediaId',
            builder: (_, state) => Scaffold(
              body: Text(
                'player-${state.pathParameters['mediaId']}-${state.uri.queryParameters['start'] ?? 'keep'}',
              ),
            ),
            routes: [
              GoRoute(
                path: 'craft',
                builder: (_, state) => CraftScreen(
                  returnContext: parseCraftReturnContext(state.uri),
                ),
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);
      final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            authCtrlProvider.overrideWith(_SignedInAuth.new),
            appPreferencesCtrlProvider.overrideWith(
              () => FakeAppPreferencesCtrl(
                initial: const AppPreferencesState(
                  locale: Locale('en'),
                  learningLanguage: 'en-US',
                  nativeLanguage: 'zh-CN',
                ),
              ),
            ),
            craftEntriesControllerProvider.overrideWith(() => spy),
            craftEntriesStreamProvider.overrideWith(
              (ref) => Stream.value(const <CraftEntryModel>[]),
            ),
          ],
          child: MaterialApp.router(
            routerConfig: router,
            theme: ThemeData(
              colorScheme: scheme,
              extensions: [EnjoyThemeTokens.build(scheme)],
            ),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      await tester.tap(find.text(l10n.craftEmptyChip1));
      await tester.pumpAndSettle();
      expect(spy.submitCalls(), 1);
      expect(router.state.uri.path, '/player/orig-media/craft');

      await tester.tap(find.text('Back to player'));
      await tester.pumpAndSettle();
      expect(find.text('player-orig-media-keep'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    },
  );

  testWidgets(
    'shows success notice when saving to Library with allowOpenPlayer false',
    (tester) async {
      final spy = _LongTextCraftController();
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
      final now = DateTime.utc(2026, 12, 23, 10);
      final entry = CraftEntryModel(
        id: 'entry-1',
        inputKind: CraftInputKind.text,
        inputMode: CraftInputMode.nativeOrMixed,
        sourceText: 'test source',
        targetLanguage: 'en-US',
        naturalText: 'A natural sentence.',
        conciseText: 'A short one.',
        formalText: 'A formal sentence.',
        createdAt: now,
        updatedAt: now,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            authCtrlProvider.overrideWith(_SignedInAuth.new),
            appPreferencesCtrlProvider.overrideWith(
              () => FakeAppPreferencesCtrl(
                initial: const AppPreferencesState(
                  locale: Locale('en'),
                  learningLanguage: 'en-US',
                  nativeLanguage: 'zh-CN',
                ),
              ),
            ),
            craftEntriesControllerProvider.overrideWith(() => spy),
          ],
          child: MaterialApp(
            scaffoldMessengerKey: appScaffoldMessengerKey,
            theme: ThemeData(
              colorScheme: scheme,
              extensions: [EnjoyThemeTokens.build(scheme)],
            ),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: CustomScrollView(
                slivers: [
                  CraftDayGroupedFeed(
                    feed: [entry],
                    state: const CraftEntriesState(focusedEntryId: 'entry-1'),
                    isWide: false,
                    allowOpenPlayer: false,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      await tester.tap(find.byTooltip(l10n.craftMoreActionsTooltip));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.craftSaveToLibraryAction));
      await tester.pumpAndSettle();

      expect(find.text(l10n.craftSaveToLibrarySuccess), findsOneWidget);
    },
  );
}
