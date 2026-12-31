import 'dart:async';

import 'package:cross_file/cross_file.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/library/application/library_repository_provider.dart';
import 'package:enjoy_player/features/library/data/library_repository.dart';
import 'package:enjoy_player/features/library/presentation/library_actions.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../fakes/fakes.dart';

const _profile = UserProfile(
  id: 'u-1',
  email: 'a@b.com',
  name: 'User',
  learningLanguage: 'en',
);

class _StubLibraryRepo implements MediaLibraryRepository {
  _StubLibraryRepo({this.failNames = const {}, this.gate});

  final Set<String> failNames;
  final Completer<void>? gate;
  final List<String> importedNames = [];
  int importInvocationCount = 0;
  int _seq = 0;

  @override
  Future<String> importMedia(
    XFile file, {
    required String signedInUserId,
    String contentLanguage = 'und',
  }) async {
    importInvocationCount++;
    final pending = gate;
    if (pending != null) {
      await pending.future;
    }
    if (failNames.contains(file.name)) {
      throw const FileFailure('disk error');
    }
    importedNames.add(file.name);
    _seq++;
    return 'media-$_seq';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

Widget _wrap({
  required _StubLibraryRepo repo,
  required Future<void> Function(BuildContext, WidgetRef) onTap,
  GoRouter? routerOverride,
}) {
  final router =
      routerOverride ??
      GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => Scaffold(
              body: Consumer(
                builder: (context, ref, _) {
                  ref.watch(authCtrlProvider);
                  ref.watch(appPreferencesCtrlProvider);
                  return Center(
                    child: state.uri.queryParameters['sample'] == '1'
                        ? const Text('SampleLaunched')
                        : TextButton(
                            onPressed: () => unawaited(onTap(context, ref)),
                            child: const Text('import'),
                          ),
                  );
                },
              ),
            ),
          ),
          GoRoute(
            path: '/other',
            builder: (_, _) => const Scaffold(body: Text('OtherScreen')),
          ),
          GoRoute(
            path: '/player/:mediaId',
            builder: (_, state) => Scaffold(
              body: Text('Player:${state.pathParameters['mediaId']}'),
            ),
          ),
        ],
      );
  if (routerOverride == null) {
    addTearDown(router.dispose);
  }

  final scheme = ColorScheme.fromSeed(seedColor: Colors.teal);
  final container = ProviderContainer(
    overrides: [
      authCtrlProvider.overrideWith(
        () => FakeAuthCtrl.signedIn(profile: _profile),
      ),
      appPreferencesCtrlProvider.overrideWith(FakeAppPreferencesCtrl.new),
      mediaLibraryRepositoryProvider.overrideWithValue(repo),
    ],
  );
  addTearDown(container.dispose);

  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(
      theme: ThemeData(
        colorScheme: scheme,
        extensions: [EnjoyThemeTokens.build(scheme)],
      ),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      scaffoldMessengerKey: appScaffoldMessengerKey,
      routerConfig: router,
    ),
  );
}

void main() {
  testWidgets(
    'imports multiple local media files and summarizes batch result',
    (tester) async {
      final repo = _StubLibraryRepo();
      await tester.pumpWidget(
        _wrap(
          repo: repo,
          onTap: (context, ref) => importMediaFromPicker(
            context,
            ref,
            pickFiles: () async => const [
              (path: '/tmp/a.mp4', name: 'a.mp4'),
              (path: '/tmp/b.mp3', name: 'b.mp3'),
            ],
          ),
        ),
      );

      await tester.tap(find.text('import'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('English (US)'));
      await tester.pumpAndSettle();

      expect(repo.importedNames, orderedEquals(['a.mp4', 'b.mp3']));
      expect(find.text('Imported 2 items'), findsOneWidget);
    },
  );

  testWidgets(
    'shows failure exits (retry, subtitle, sample) on import failure',
    (tester) async {
      final repo = _StubLibraryRepo(failNames: {'bad.mp4'});
      var subtitlePicked = false;

      await tester.pumpWidget(
        _wrap(
          repo: repo,
          onTap: (context, ref) => importMediaFromPicker(
            context,
            ref,
            pickFiles: () async => const [
              (path: '/tmp/bad.mp4', name: 'bad.mp4'),
            ],
            onChooseSubtitle: () => subtitlePicked = true,
          ),
        ),
      );

      await tester.tap(find.text('import'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('English (US)'));
      await tester.pumpAndSettle();

      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Choose subtitle file'), findsOneWidget);
      expect(find.text('Try sample clip'), findsOneWidget);

      await tester.tap(find.text('Choose subtitle file'));
      await tester.pumpAndSettle();
      expect(subtitlePicked, isTrue);

      await tester.tap(find.text('import'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('English (US)'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Try sample clip'));
      await tester.pumpAndSettle();
      expect(find.text('SampleLaunched'), findsOneWidget);
    },
  );

  testWidgets('retries only failed files on partial batch failure', (
    tester,
  ) async {
    final repo = _StubLibraryRepo(failNames: {'retry.mp3'});

    await tester.pumpWidget(
      _wrap(
        repo: repo,
        onTap: (context, ref) => importMediaFromPicker(
          context,
          ref,
          pickFiles: () async => const [
            (path: '/tmp/ok.mp4', name: 'ok.mp4'),
            (path: '/tmp/retry.mp3', name: 'retry.mp3'),
          ],
        ),
      ),
    );

    await tester.tap(find.text('import'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English (US)'));
    await tester.pumpAndSettle();

    expect(find.text('Imported 1 of 2. 1 failed.'), findsOneWidget);
    expect(repo.importedNames, orderedEquals(['ok.mp4']));

    repo.failNames.clear();
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(repo.importedNames, orderedEquals(['ok.mp4', 'retry.mp3']));
    expect(find.text('Player:media-2'), findsOneWidget);
  });

  testWidgets(
    'dismisses root progress dialog cleanly if caller unmounts mid-import',
    (tester) async {
      final gate = Completer<void>();
      final repo = _StubLibraryRepo(gate: gate);
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => Scaffold(
              body: Consumer(
                builder: (context, ref, _) {
                  ref.watch(authCtrlProvider);
                  ref.watch(appPreferencesCtrlProvider);
                  return Center(
                    child: TextButton(
                      onPressed: () => unawaited(
                        importMediaFromPicker(
                          context,
                          ref,
                          pickFiles: () async => const [
                            (path: '/tmp/a.mp4', name: 'a.mp4'),
                            (path: '/tmp/b.mp3', name: 'b.mp3'),
                          ],
                        ),
                      ),
                      child: const Text('import'),
                    ),
                  );
                },
              ),
            ),
          ),
          GoRoute(
            path: '/other',
            builder: (_, _) => const Scaffold(body: Text('OtherScreen')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        _wrap(repo: repo, routerOverride: router, onTap: (_, _) async {}),
      );

      await tester.tap(find.text('import'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('English (US)'));
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(find.byType(AlertDialog), findsOneWidget);

      router.go('/other');
      await tester.pump();
      await tester.pump();

      gate.complete();
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('OtherScreen'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'shows determinate batch progress bar and cancels remaining files cleanly',
    (tester) async {
      final gate = Completer<void>();
      final repo = _StubLibraryRepo(gate: gate);

      await tester.pumpWidget(
        _wrap(
          repo: repo,
          onTap: (context, ref) => importMediaFromPicker(
            context,
            ref,
            pickFiles: () async => const [
              (path: '/tmp/a.mp4', name: 'a.mp4'),
              (path: '/tmp/b.mp3', name: 'b.mp3'),
            ],
          ),
        ),
      );

      await tester.tap(find.text('import'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('English (US)'));
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(
        find.byKey(const ValueKey('import-batch-progress-fill')),
        findsOneWidget,
      );
      expect(find.text('1/2'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pump();
      expect(find.text('Cancelling after current file…'), findsOneWidget);

      gate.complete();
      await tester.pumpAndSettle();

      expect(repo.importedNames, orderedEquals(['a.mp4']));
      expect(
        find.text('Imported 1 of 2 items before cancelling.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'per-file timeout escapes into failure dialog with recovery rows in content',
    (tester) async {
      final neverCompletes = Completer<void>();
      final repo = _StubLibraryRepo(gate: neverCompletes);

      await tester.pumpWidget(
        _wrap(
          repo: repo,
          onTap: (context, ref) => importMediaFromPicker(
            context,
            ref,
            perFileTimeout: const Duration(milliseconds: 50),
            pickFiles: () async => const [
              (path: '/tmp/hung.mp4', name: 'hung.mp4'),
            ],
          ),
        ),
      );

      await tester.tap(find.text('import'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('English (US)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();

      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Try sample clip'), findsOneWidget);
      final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
      expect(dialog.actions, hasLength(2));
    },
  );

  testWidgets(
    'retry after per-file timeout reuses in-flight import settled before retry without duplicating',
    (tester) async {
      final gate = Completer<void>();
      final repo = _StubLibraryRepo(gate: gate);

      await tester.pumpWidget(
        _wrap(
          repo: repo,
          onTap: (context, ref) => importMediaFromPicker(
            context,
            ref,
            perFileTimeout: const Duration(milliseconds: 50),
            pickFiles: () async => const [
              (path: '/tmp/slow.mp4', name: 'slow.mp4'),
            ],
          ),
        ),
      );

      await tester.tap(find.text('import'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('English (US)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();

      expect(find.text('Retry'), findsOneWidget);
      expect(repo.importInvocationCount, 1);

      gate.complete();
      await tester.pump();

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(repo.importInvocationCount, 1);
      expect(repo.importedNames, orderedEquals(['slow.mp4']));
      expect(find.text('Player:media-1'), findsOneWidget);
    },
  );

  testWidgets(
    'retry while timed-out import is still in flight awaits original call without duplicating',
    (tester) async {
      final gate = Completer<void>();
      final repo = _StubLibraryRepo(gate: gate);

      await tester.pumpWidget(
        _wrap(
          repo: repo,
          onTap: (context, ref) => importMediaFromPicker(
            context,
            ref,
            perFileTimeout: const Duration(milliseconds: 50),
            pickFiles: () async => const [
              (path: '/tmp/slow.mp4', name: 'slow.mp4'),
            ],
          ),
        ),
      );

      await tester.tap(find.text('import'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('English (US)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();

      expect(find.text('Retry'), findsOneWidget);
      expect(repo.importInvocationCount, 1);

      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump();
      expect(repo.importInvocationCount, 1);

      gate.complete();
      await tester.pumpAndSettle();

      expect(repo.importInvocationCount, 1);
      expect(repo.importedNames, orderedEquals(['slow.mp4']));
      expect(find.text('Player:media-1'), findsOneWidget);
    },
  );
}
