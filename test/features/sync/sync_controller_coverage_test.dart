import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/settings_keys.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/sync/application/sync_controller.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/sync/data/sync_queue_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../fakes/fake_auth_ctrl.dart';
import '_sync_engine_test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SyncCtrl.triggerSync', () {
    test('returns signed-out error when not authenticated', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);

      final container = ProviderContainer(
        overrides: [
          authCtrlProvider.overrideWith(FakeAuthCtrl.signedOut),
          appDatabaseProvider.overrideWithValue(db),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      container.read(syncCtrlProvider);

      final result = await container
          .read(syncCtrlProvider.notifier)
          .triggerSync();

      expect(result.success, isFalse);
      expect(result.synced, 0);
      expect(result.failed, 0);
      expect(result.errors, contains('Signed out'));
    });

    test('performs fullSync when signed in and persists timestamp', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final engine = buildSyncTestEngine(db, permissiveSyncMock());

      final container = ProviderContainer(
        overrides: [
          authCtrlProvider.overrideWith(() => FakeAuthCtrl.signedIn()),
          appDatabaseProvider.overrideWithValue(db),
          syncEngineProvider.overrideWithValue(engine),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      container.read(syncCtrlProvider);

      final result = await container
          .read(syncCtrlProvider.notifier)
          .triggerSync();

      expect(result.success, isTrue);
      final ts = await db.settingsDao.getValue(
        SettingsKeys.syncLastFullSyncAt.name,
      );
      expect(ts, isNotNull);
    });

    test('passes resetFailed option through to engine', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final queue = SyncQueueRepository(db);

      final id = await queue.addOrUpsert(
        entityType: 'video',
        entityId: 'v-rf',
        action: 'delete',
      );
      await queue.markPermanentlyFailed(id, error: 'old');

      final engine = buildSyncTestEngine(db, permissiveSyncMock());
      final container = ProviderContainer(
        overrides: [
          authCtrlProvider.overrideWith(() => FakeAuthCtrl.signedIn()),
          appDatabaseProvider.overrideWithValue(db),
          syncEngineProvider.overrideWithValue(engine),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      container.read(syncCtrlProvider);

      final result = await container
          .read(syncCtrlProvider.notifier)
          .triggerSync(resetFailed: true);

      expect(result.success, isTrue);
      expect(await queue.pendingItems(), isEmpty);
    });

    test('does not persist timestamp when sync fails', () async {
      final mock = MockClient((request) async {
        if (request.method == 'GET') {
          return http.Response(
            '{"error": "fail"}',
            500,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('fail', 500);
      });

      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final engine = buildSyncTestEngine(db, mock);

      final container = ProviderContainer(
        overrides: [
          authCtrlProvider.overrideWith(() => FakeAuthCtrl.signedIn()),
          appDatabaseProvider.overrideWithValue(db),
          syncEngineProvider.overrideWithValue(engine),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      container.read(syncCtrlProvider);

      final result = await container
          .read(syncCtrlProvider.notifier)
          .triggerSync();

      expect(result.success, isFalse);
      final ts = await db.settingsDao.getValue(
        SettingsKeys.syncLastFullSyncAt.name,
      );
      expect(ts, isNull);
    });
  });

  group('SyncCtrl.kickDrain', () {
    test('is a no-op when signed out', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);

      final container = ProviderContainer(
        overrides: [
          authCtrlProvider.overrideWith(FakeAuthCtrl.signedOut),
          appDatabaseProvider.overrideWithValue(db),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      container.read(syncCtrlProvider);

      container.read(syncCtrlProvider.notifier).kickDrain();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });

    test('drains queue when signed in', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final queue = SyncQueueRepository(db);
      await queue.addOrUpsert(
        entityType: 'video',
        entityId: 'v-kick',
        action: 'delete',
      );

      final engine = buildSyncTestEngine(db, permissiveSyncMock());
      final container = ProviderContainer(
        overrides: [
          authCtrlProvider.overrideWith(() => FakeAuthCtrl.signedIn()),
          appDatabaseProvider.overrideWithValue(db),
          syncEngineProvider.overrideWithValue(engine),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      container.read(syncCtrlProvider);

      container.read(syncCtrlProvider.notifier).kickDrain();

      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(await queue.pendingItems(), isEmpty);
    });
  });

  group('SyncCtrl._persistLastFullSyncTimestamp', () {
    test('handles DB write failure gracefully', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      final engine = buildSyncTestEngine(db, permissiveSyncMock());

      final container = ProviderContainer(
        overrides: [
          authCtrlProvider.overrideWith(() => FakeAuthCtrl.signedIn()),
          appDatabaseProvider.overrideWithValue(db),
          syncEngineProvider.overrideWithValue(engine),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      container.read(syncCtrlProvider);

      await db.close();

      try {
        await container.read(syncCtrlProvider.notifier).triggerSync();
      } catch (_) {}
    });
  });

  group('SyncCtrl build and dispose', () {
    test('initializes with counter 0 and disposes cleanly', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);

      final container = ProviderContainer(
        overrides: [
          authCtrlProvider.overrideWith(FakeAuthCtrl.signedOut),
          appDatabaseProvider.overrideWithValue(db),
        ],
      );

      await container.read(authCtrlProvider.future);
      final value = container.read(syncCtrlProvider);
      expect(value, 0);

      container.dispose();
    });
  });
}
