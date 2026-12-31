import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_refresh_indicator.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/auth_required_callout.dart';
import 'package:enjoy_player/features/settings/presentation/sync_status_screen.dart';
import 'package:enjoy_player/features/sync/application/sync_controller.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/sync/domain/sync_queue_snapshot.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

class _SignedInAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(
    profile: UserProfile(id: 'u1', email: 'a@b.com', name: 'Test'),
  );
}

class _SignedOutAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedOut();
}

class _FakeSyncCtrl extends SyncCtrl {
  int _pullFreshCalls = 0;

  int pullFreshCalls() => _pullFreshCalls;

  @override
  int build() => 0;

  @override
  Future<SyncResult> pullVocabularyFresh() async {
    _pullFreshCalls++;
    return const SyncResult(success: true, synced: 2, failed: 0);
  }
}

Widget _harness({required List<Override> overrides}) {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF7B61FF),
    brightness: Brightness.dark,
  );
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      theme: ThemeData(
        colorScheme: scheme,
        useMaterial3: true,
        brightness: Brightness.dark,
        extensions: [EnjoyThemeTokens.build(scheme)],
      ),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const SyncStatusScreen(),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SyncStatusScreen', () {
    testWidgets('shows auth required callout when signed out', (tester) async {
      await tester.pumpWidget(
        _harness(
          overrides: [
            authCtrlProvider.overrideWith(_SignedOutAuthCtrl.new),
            syncQueueSnapshotProvider.overrideWith(
              (ref) => Stream.value(
                const SyncQueueSnapshot(
                  retryablePending: 0,
                  permanentlyFailed: 0,
                  detailItems: [],
                ),
              ),
            ),
            syncLastFullSyncAtProvider.overrideWith((ref) async => null),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AuthRequiredCallout), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows sync stats when signed in with empty queue', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(
          overrides: [
            authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
            syncQueueSnapshotProvider.overrideWith(
              (ref) => Stream.value(
                const SyncQueueSnapshot(
                  retryablePending: 0,
                  permanentlyFailed: 0,
                  detailItems: [],
                ),
              ),
            ),
            syncLastFullSyncAtProvider.overrideWith((ref) async => null),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));

      expect(
        find.text(l10n.syncScreenLastSyncLabel.toUpperCase()),
        findsOneWidget,
      );
      expect(find.text(l10n.syncScreenLastSyncNever), findsOneWidget);

      expect(find.text(l10n.syncScreenStatRetryable), findsOneWidget);
      expect(find.text(l10n.syncScreenStatFailed), findsOneWidget);
      expect(find.text('0'), findsNWidgets(2));

      expect(find.text(l10n.syncScreenSyncNow), findsOneWidget);

      expect(find.text(l10n.syncScreenRetryFailed), findsOneWidget);
      expect(find.text(l10n.syncScreenRepullVocabulary), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    testWidgets('shows formatted last sync time when available', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(
          overrides: [
            authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
            syncQueueSnapshotProvider.overrideWith(
              (ref) => Stream.value(
                const SyncQueueSnapshot(
                  retryablePending: 0,
                  permanentlyFailed: 0,
                  detailItems: [],
                ),
              ),
            ),
            syncLastFullSyncAtProvider.overrideWith(
              (ref) async => '2025-01-15T10:30:00.000Z',
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));

      expect(find.text(l10n.syncScreenLastSyncNever), findsNothing);
      expect(find.textContaining('2025'), findsOneWidget);
      final local = DateTime.tryParse('2025-01-15T10:30:00.000Z')!.toLocal();
      expect(
        find.text(
          '${DateFormat.yMMMd('en').format(local)} · '
          '${DateFormat.Hm('en').format(local)}',
        ),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets('shows the same-year last sync stamp without the year', (
      tester,
    ) async {
      final sameYearIso = _sameYearLastSyncIso(DateTime.now());
      await tester.pumpWidget(
        _harness(
          overrides: [
            authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
            syncQueueSnapshotProvider.overrideWith(
              (ref) => Stream.value(
                const SyncQueueSnapshot(
                  retryablePending: 0,
                  permanentlyFailed: 0,
                  detailItems: [],
                ),
              ),
            ),
            syncLastFullSyncAtProvider.overrideWith((ref) async => sameYearIso),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final parsed = DateTime.tryParse(sameYearIso)!;
      final shortStamp =
          '${DateFormat.MMMd('en').format(parsed)} · '
          '${DateFormat.Hm('en').format(parsed)}';
      final yearStamp =
          '${DateFormat.yMMMd('en').format(parsed)} · '
          '${DateFormat.Hm('en').format(parsed)}';
      if (parsed.year == DateTime.now().year) {
        expect(find.text(shortStamp), findsOneWidget);
        expect(find.text(yearStamp), findsNothing);
      } else {
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is Text &&
                (widget.data == shortStamp || widget.data == yearStamp),
          ),
          findsOneWidget,
        );
      }

      expect(tester.takeException(), isNull);
    });

    testWidgets('shows non-zero queue counts with detail rows', (tester) async {
      final detailItems = [
        SyncQueueDetailItem(
          id: 1,
          entityType: 'vocabulary',
          entityId: 'v-123',
          action: 'upsert',
          retryCount: 2,
          error: 'network timeout',
          createdAt: DateTime(2025, 1, 10),
          isPermanentlyFailed: false,
        ),
        SyncQueueDetailItem(
          id: 2,
          entityType: 'recording',
          entityId: 'r-456',
          action: 'delete',
          retryCount: 5,
          error: null,
          createdAt: DateTime(2025, 1, 11),
          isPermanentlyFailed: true,
        ),
      ];

      await tester.pumpWidget(
        _harness(
          overrides: [
            authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
            syncQueueSnapshotProvider.overrideWith(
              (ref) => Stream.value(
                SyncQueueSnapshot(
                  retryablePending: 3,
                  permanentlyFailed: 2,
                  detailItems: detailItems,
                ),
              ),
            ),
            syncLastFullSyncAtProvider.overrideWith((ref) async => null),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));

      expect(find.text('3'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);

      expect(find.text(l10n.syncQueueDetails.toUpperCase()), findsOneWidget);

      await tester.pumpAndSettle();

      expect(find.textContaining('vocabulary'), findsWidgets);
      expect(find.textContaining('Recording'), findsOneWidget);
      expect(find.text('Failed'), findsOneWidget);
      expect(find.text('Waiting'), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    testWidgets('shows empty queue message when detail rows are empty', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(
          overrides: [
            authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
            syncQueueSnapshotProvider.overrideWith(
              (ref) => Stream.value(
                const SyncQueueSnapshot(
                  retryablePending: 0,
                  permanentlyFailed: 0,
                  detailItems: [],
                ),
              ),
            ),
            syncLastFullSyncAtProvider.overrideWith((ref) async => null),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));

      await tester.pumpAndSettle();

      expect(find.text(l10n.syncQueueEmpty), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('retry failed button is enabled when permanentlyFailed > 0', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(
          overrides: [
            authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
            syncQueueSnapshotProvider.overrideWith(
              (ref) => Stream.value(
                const SyncQueueSnapshot(
                  retryablePending: 1,
                  permanentlyFailed: 4,
                  detailItems: [],
                ),
              ),
            ),
            syncLastFullSyncAtProvider.overrideWith((ref) async => null),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));

      final retryButton = tester.widget<EnjoyButton>(
        find.ancestor(
          of: find.text(l10n.syncScreenRetryFailed),
          matching: find.byType(EnjoyButton),
        ),
      );
      expect(retryButton.onPressed, isNotNull);

      expect(tester.takeException(), isNull);
    });

    testWidgets('shows error text when snapshot stream errors', (tester) async {
      await tester.pumpWidget(
        _harness(
          overrides: [
            authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
            syncQueueSnapshotProvider.overrideWith(
              (ref) => Stream.error(Exception('db failure')),
            ),
            syncLastFullSyncAtProvider.overrideWith((ref) async => null),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text(l10n.errorGenericLoadFailed), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      're-pull vocabulary button confirms before triggering pullVocabularyFresh',
      (tester) async {
        final fakeSyncCtrl = _FakeSyncCtrl();
        await tester.pumpWidget(
          _harness(
            overrides: [
              authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
              syncCtrlProvider.overrideWith(() => fakeSyncCtrl),
              syncQueueSnapshotProvider.overrideWith(
                (ref) => Stream.value(
                  const SyncQueueSnapshot(
                    retryablePending: 0,
                    permanentlyFailed: 0,
                    detailItems: [],
                  ),
                ),
              ),
              syncLastFullSyncAtProvider.overrideWith((ref) async => null),
            ],
          ),
        );
        await tester.pumpAndSettle();

        final l10n = lookupAppLocalizations(const Locale('en'));
        await tester.tap(find.text(l10n.syncScreenRepullVocabulary));
        await tester.pumpAndSettle();

        expect(
          find.text(l10n.syncRepullVocabularyConfirmMessage),
          findsOneWidget,
        );
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(fakeSyncCtrl.pullFreshCalls(), 0);

        await tester.tap(find.text(l10n.syncScreenRepullVocabulary));
        await tester.pumpAndSettle();
        await tester.tap(find.text(l10n.syncScreenRepullVocabulary).last);
        await tester.pumpAndSettle();

        expect(fakeSyncCtrl.pullFreshCalls(), 1);
        expect(find.text(l10n.syncSnackSuccess), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'mounts pull-to-refresh, offline callout, localized entity types, truncation footer, and error detail sheet',
      (tester) async {
        final detailItems = [
          SyncQueueDetailItem(
            id: 10,
            entityType: 'craft_entry',
            entityId: 'craft-1',
            action: 'create',
            retryCount: 1,
            error: 'HTTP 503 service unavailable from upstream proxy',
            createdAt: DateTime(2025, 2, 1),
            isPermanentlyFailed: false,
          ),
          SyncQueueDetailItem(
            id: 11,
            entityType: 'youtube_transcript',
            entityId: 'yt-99',
            action: 'update',
            retryCount: 3,
            error: null,
            createdAt: DateTime(2025, 2, 2),
            isPermanentlyFailed: true,
          ),
        ];

        await tester.pumpWidget(
          _harness(
            overrides: [
              authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
              syncStatusOfflineProvider.overrideWithValue(true),
              syncQueueSnapshotProvider.overrideWith(
                (ref) => Stream.value(
                  SyncQueueSnapshot(
                    retryablePending: 50,
                    permanentlyFailed: 25,
                    detailItems: detailItems,
                  ),
                ),
              ),
              syncLastFullSyncAtProvider.overrideWith((ref) async => null),
            ],
          ),
        );
        await tester.pumpAndSettle();

        final l10n = lookupAppLocalizations(const Locale('en'));

        expect(find.byType(EnjoyRefreshIndicator), findsOneWidget);
        expect(find.text(l10n.syncOfflineNotice), findsOneWidget);
        expect(find.textContaining(l10n.syncEntityCraftEntry), findsOneWidget);
        expect(
          find.textContaining(l10n.syncEntityYoutubeTranscript),
          findsOneWidget,
        );
        expect(find.textContaining(l10n.syncActionCreate), findsOneWidget);
        expect(find.textContaining(l10n.syncActionUpdate), findsOneWidget);
        expect(
          find.text(l10n.syncQueueShowingCount('2', '75')),
          findsOneWidget,
        );

        final errorFinder = find.text(
          'HTTP 503 service unavailable from upstream proxy',
        );
        await tester.ensureVisible(errorFinder);
        await tester.pumpAndSettle();
        await tester.tap(errorFinder);
        await tester.pumpAndSettle();

        expect(find.text(l10n.syncQueueErrorDetailTitle), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}

String _sameYearLastSyncIso(DateTime now) {
  final ahead = now.add(const Duration(days: 3));
  final awayFromToday = ahead.year == now.year
      ? ahead
      : now.subtract(const Duration(days: 3));
  return DateTime(
    awayFromToday.year,
    awayFromToday.month,
    awayFromToday.day,
    10,
    30,
  ).toIso8601String();
}
