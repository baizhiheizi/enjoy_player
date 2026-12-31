import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:drift/native.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_chrome_icon.dart';
import 'package:enjoy_player/core/theme/widgets/nav_item_pill.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/library/application/library_search_provider.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/sync/domain/sync_queue_snapshot.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/shell/app_sidebar.dart';
import 'package:enjoy_player/shell/app_sidebar_widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/chrome_icon_finders.dart';

class _SignedInAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(
    profile: UserProfile(id: 'u1', email: 't@example.com', name: 'An Lee'),
  );
}

GoRouter _router(String initial) => GoRouter(
  initialLocation: initial,
  routes: [
    for (final path in const [
      '/',
      '/discover',
      '/library',
      '/vocabulary',
      '/craft',
      '/settings',
    ])
      GoRoute(
        path: path,
        builder: (_, _) => const Scaffold(body: AppSidebar()),
      ),
  ],
);

Widget _host(ProviderContainer container, GoRouter router) {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF7B61FF),
    brightness: Brightness.dark,
  );
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(
      theme: ThemeData(
        colorScheme: scheme,
        useMaterial3: true,
        brightness: Brightness.dark,
        extensions: [EnjoyThemeTokens.build(scheme)],
      ),
      locale: const Locale('en', 'US'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets(
    'AppSidebar uses EnjoyChromeGlyph.craft and filled selected icons across all destinations',
    (tester) async {
      final routesToGlyphs = <String, EnjoyChromeGlyph>{
        '/': EnjoyChromeGlyph.home,
        '/discover': EnjoyChromeGlyph.compass,
        '/library': EnjoyChromeGlyph.library,
        '/vocabulary': EnjoyChromeGlyph.vocabulary,
        '/craft': EnjoyChromeGlyph.craft,
        '/settings': EnjoyChromeGlyph.gear,
      };

      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      for (final entry in routesToGlyphs.entries) {
        final router = _router(entry.key);
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            deviceGlobalAppDatabaseProvider.overrideWithValue(db),
          ],
        );
        addTearDown(() {
          router.dispose();
          container.dispose();
        });

        await tester.pumpWidget(_host(container, router));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(
          findFilledChromeIcon(entry.value),
          findsOneWidget,
          reason:
              'selected route ${entry.key} should render filled ${entry.value}',
        );
        final pills = tester
            .widgetList<NavItemPill>(find.byType(NavItemPill))
            .toList();
        expect(pills, hasLength(6));
      }
    },
  );

  testWidgets(
    'SidebarSyncStatusLine shows warning/danger on failed, refresh/ink2 on pending, check on upToDate',
    (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      Future<void> pumpSnapshot(SyncQueueSnapshot snapshot) async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        final router = _router('/');
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            deviceGlobalAppDatabaseProvider.overrideWithValue(db),
            authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
            syncQueueSnapshotProvider.overrideWith(
              (ref) => Stream.value(snapshot),
            ),
          ],
        );
        addTearDown(() {
          router.dispose();
          container.dispose();
        });
        await tester.pumpWidget(_host(container, router));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
      }

      await pumpSnapshot(
        const SyncQueueSnapshot(
          retryablePending: 2,
          permanentlyFailed: 1,
          detailItems: [],
        ),
      );
      final tokens = EnjoyThemeTokens.of(
        tester.element(find.byType(SidebarSyncStatusLine)),
      );
      final failedIcon = tester.widget<Icon>(
        find.descendant(
          of: find.byType(SidebarSyncStatusLine),
          matching: find.byType(Icon),
        ),
      );
      expect(failedIcon.icon, EnjoyIcons.warning);
      expect(failedIcon.color, tokens.danger);

      await pumpSnapshot(
        const SyncQueueSnapshot(
          retryablePending: 3,
          permanentlyFailed: 0,
          detailItems: [],
        ),
      );
      final pendingIcon = tester.widget<Icon>(
        find.descendant(
          of: find.byType(SidebarSyncStatusLine),
          matching: find.byType(Icon),
        ),
      );
      expect(pendingIcon.icon, EnjoyIcons.refresh);
      expect(pendingIcon.color, tokens.ink2);

      await pumpSnapshot(
        const SyncQueueSnapshot(
          retryablePending: 0,
          permanentlyFailed: 0,
          detailItems: [],
        ),
      );
      final okIcon = tester.widget<Icon>(
        find.descendant(
          of: find.byType(SidebarSyncStatusLine),
          matching: find.byType(Icon),
        ),
      );
      expect(okIcon.icon, EnjoyIcons.check);
      expect(okIcon.color, tokens.originalInk);
    },
  );

  testWidgets(
    'SidebarSearchBox uses superellipse border and shows clear button when non-empty',
    (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final router = _router('/library');
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          deviceGlobalAppDatabaseProvider.overrideWithValue(db),
        ],
      );
      addTearDown(() {
        router.dispose();
        container.dispose();
      });

      await tester.pumpWidget(_host(container, router));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.decoration?.border, InputBorder.none);
      expect(find.byIcon(EnjoyIcons.close), findsNothing);

      final superellipseBox = find.descendant(
        of: find.byType(SidebarSearchBox),
        matching: find.byWidgetPredicate(
          (w) =>
              w is DecoratedBox &&
              w.decoration is ShapeDecoration &&
              (w.decoration as ShapeDecoration).shape
                  is RoundedSuperellipseBorder,
        ),
      );
      expect(superellipseBox, findsOneWidget);

      await tester.enterText(find.byType(TextField), 'podcast');
      await tester.pump();
      expect(find.byIcon(EnjoyIcons.close), findsOneWidget);

      await tester.tap(find.byIcon(EnjoyIcons.close));
      await tester.pump();

      expect(textField.controller?.text, isEmpty);
      expect(container.read(librarySearchProvider), isEmpty);
      expect(find.byIcon(EnjoyIcons.close), findsNothing);
    },
  );
}
