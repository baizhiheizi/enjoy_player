import 'dart:io';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/data/api/services/api_providers.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_controller.dart';
import 'package:enjoy_player/features/craft/application/craft_preferences_provider.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import '../../../fakes/fake_craft_apis.dart';
import '../../../helpers/fake_mic_recorder.dart';
import '../../../helpers/temp_dir_cleanup.dart';
import '../../../support/test_path_provider.dart';
import '_craft_entries_test_harness.dart';

void main() {
  group('Craft tombstones and orphan take sweeps', () {
    test('finalized delete removes the retained take; undo keeps it', () async {
      final timers = <FakeTimer>[];
      final h = await createCraftEchoHarness(
        assessment: SucceedingAssessmentCapability(),
      );
      h.ctrl.tombstoneTimerFactory = (duration, callback) {
        final timer = FakeTimer(duration, callback);
        timers.add(timer);
        return timer;
      };

      await h.ctrl.startMiniEcho(h.model);
      await h.ctrl.stopMiniEchoAndAssess(h.model);
      final row = await h.db.craftEntryDao.getById('entry-echo');
      final takeFile = File(row!.lastTakePath!);
      expect(await takeFile.exists(), isTrue);

      await h.ctrl.softDeleteEntry(h.model);
      expect(await takeFile.exists(), isTrue);

      await h.ctrl.undoDelete(h.model.id);
      timers.single.fire();
      await pumpEventQueue();
      expect(await takeFile.exists(), isTrue);

      await h.ctrl.softDeleteEntry(h.model);
      timers.last.fire();
      await awaitFileRemoved(takeFile);
      expect(await takeFile.exists(), isFalse);
    });

    test(
      'orphaned takes are swept on sign-in while referenced takes survive',
      () async {
        final auth = newMutableCraftAuth();
        final h = await createCraftEchoHarness(
          assessment: SucceedingAssessmentCapability(),
          auth: auth,
        );

        await h.ctrl.startMiniEcho(h.model);
        await h.ctrl.stopMiniEchoAndAssess(h.model);
        final row = await h.db.craftEntryDao.getById('entry-echo');
        final referenced = File(row!.lastTakePath!);
        final orphan = File(
          p.join(h.root.path, 'craft_takes', 'u1', 'craft_echo_orphan.wav'),
        );
        await orphan.parent.create(recursive: true);
        await orphan.writeAsBytes(const [9]);

        auth.switchTo('u1');
        final deadline = DateTime.now().add(const Duration(seconds: 5));
        while (await orphan.exists() && DateTime.now().isBefore(deadline)) {
          await pumpEventQueue();
        }

        expect(await orphan.exists(), isFalse);
        expect(await referenced.exists(), isTrue);
      },
    );

    test(
      'orphan sweep is scoped per account and preserves other users takes',
      () async {
        final auth = newMutableCraftAuth();
        final h = await createCraftEchoHarness(
          assessment: SucceedingAssessmentCapability(),
          auth: auth,
        );

        await h.ctrl.startMiniEcho(h.model);
        await h.ctrl.stopMiniEchoAndAssess(h.model);
        final u1Row = await h.db.craftEntryDao.getById('entry-echo');
        final u1Take = File(u1Row!.lastTakePath!);
        expect(
          p.isWithin(p.join(h.root.path, 'craft_takes', 'u1'), u1Take.path),
          isTrue,
        );
        expect(await u1Take.exists(), isTrue);

        final u2Orphan = File(
          p.join(h.root.path, 'craft_takes', 'u2', 'craft_echo_stale.wav'),
        );
        await u2Orphan.parent.create(recursive: true);
        await u2Orphan.writeAsBytes(const [7]);

        auth.switchTo('u2');
        final deadline = DateTime.now().add(const Duration(seconds: 5));
        while (await u2Orphan.exists() && DateTime.now().isBefore(deadline)) {
          await pumpEventQueue();
        }

        expect(await u2Orphan.exists(), isFalse);
        expect(await u1Take.exists(), isTrue);
      },
    );

    test(
      'flat legacy take deleted before sign-out is still removed when tombstone fires',
      () async {
        final timers = <FakeTimer>[];
        final auth = newMutableCraftAuth();
        final h = await createCraftEchoHarness(
          assessment: SucceedingAssessmentCapability(),
          auth: auth,
        );
        h.ctrl.tombstoneTimerFactory = (duration, callback) {
          final timer = FakeTimer(duration, callback);
          timers.add(timer);
          return timer;
        };

        final flatDir = Directory(p.join(h.root.path, 'craft_takes'))
          ..createSync(recursive: true);
        final flatTake = File(p.join(flatDir.path, 'craft_echo_entry-echo.wav'))
          ..writeAsBytesSync(buildPcm16Wav(const [12, 34]));
        await h.db.craftEntryDao.updateLastAssessment(
          'entry-echo',
          assessmentJson: null,
          assessmentVariant: 'natural',
          takePath: flatTake.path,
        );
        final model = CraftEntryModel.fromRow(
          (await h.db.craftEntryDao.getById('entry-echo'))!,
        );

        await h.ctrl.softDeleteEntry(model);
        auth.forceSignOut();
        await pumpEventQueue();

        timers.single.fire();
        await awaitFileRemoved(flatTake);
        expect(await flatTake.exists(), isFalse);
      },
    );

    test(
      'flat legacy take is still removed when signed-out enqueue throws and recovers delete on sign-in',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_tombstone_throw_',
        );
        addTearDown(() => deleteTempDir(root));
        final originalPathProvider = PathProviderPlatform.instance;
        PathProviderPlatform.instance = TestPathProvider(root.path);
        addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

        final flatDir = Directory(p.join(root.path, 'craft_takes'))
          ..createSync(recursive: true);
        final flatTake = File(p.join(flatDir.path, 'craft_echo_entry-echo.wav'))
          ..writeAsBytesSync(buildPcm16Wav(const [12, 34]));
        final entry = craftEchoEntry('entry-echo').copyWith(
          lastTakePath: flatTake.path,
          lastAssessmentVariant: CraftVariant.natural,
        );
        await db.craftEntryDao.insertRow(entry.toRow());

        final auth = newMutableCraftAuth();
        final enqueued = <(SyncEntityType, String, SyncAction)>[];
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            authCtrlProvider.overrideWith(() => auth),
            appPreferencesCtrlProvider.overrideWith(newCraftAppPrefs),
            craftPreferencesCtrlProvider.overrideWith(StubCraftPrefs.new),
            craftAiApiProvider.overrideWithValue(FakeCraftAiApi()),
            craftEntriesApiProvider.overrideWithValue(FakeCraftEntriesApi()),
            syncEnqueueProvider.overrideWithValue((type, id, action) async {
              if (auth.state.asData?.value is! AuthSignedIn) {
                throw StateError('enqueue blocked while signed out');
              }
              enqueued.add((type, id, action));
            }),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);
        final timers = <FakeTimer>[];
        ctrl.tombstoneTimerFactory = (duration, callback) {
          final timer = FakeTimer(duration, callback);
          timers.add(timer);
          return timer;
        };

        await ctrl.softDeleteEntry(entry);
        auth.forceSignOut();
        await pumpEventQueue();

        timers.single.fire();
        await awaitFileRemoved(flatTake);

        expect(await flatTake.exists(), isFalse);
        expect(enqueued, isEmpty);

        auth.switchTo('u1');
        final deadline = DateTime.now().add(const Duration(seconds: 5));
        while (enqueued.isEmpty && DateTime.now().isBefore(deadline)) {
          await pumpEventQueue();
        }
        expect(
          enqueued,
          contains((
            SyncEntityType.craftEntry,
            'entry-echo',
            SyncAction.delete,
          )),
        );
      },
    );

    test(
      'expired persisted tombstones are cleaned up and enqueued on sign-in sweep',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_expired_tombstone_',
        );
        addTearDown(() => deleteTempDir(root));
        final originalPathProvider = PathProviderPlatform.instance;
        PathProviderPlatform.instance = TestPathProvider(root.path);
        addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

        final staleTake =
            File(p.join(root.path, 'craft_takes', 'u1', 'craft_echo_stale.wav'))
              ..parent.createSync(recursive: true)
              ..writeAsBytesSync(buildPcm16Wav(const [50, -50]));
        final staleRow = craftEchoEntry('entry-stale').copyWith(
          lastTakePath: staleTake.path,
          lastAssessmentVariant: CraftVariant.natural,
        );
        await db.craftEntryDao.insertRow(staleRow.toRow());
        await db.craftEntryDao.markTombstone(
          'entry-stale',
          deletedAt: DateTime.now().toUtc().subtract(
            const Duration(seconds: 30),
          ),
        );

        expect(await db.craftEntryDao.listTakePaths(), isEmpty);

        final auth = newMutableCraftAuth();
        final enqueued = <(SyncEntityType, String, SyncAction)>[];
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            authCtrlProvider.overrideWith(() => auth),
            appPreferencesCtrlProvider.overrideWith(newCraftAppPrefs),
            craftPreferencesCtrlProvider.overrideWith(StubCraftPrefs.new),
            craftAiApiProvider.overrideWithValue(FakeCraftAiApi()),
            craftEntriesApiProvider.overrideWithValue(FakeCraftEntriesApi()),
            syncEnqueueProvider.overrideWithValue((type, id, action) async {
              enqueued.add((type, id, action));
            }),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        container.read(craftEntriesControllerProvider);

        final deadline = DateTime.now().add(const Duration(seconds: 5));
        while (await staleTake.exists() && DateTime.now().isBefore(deadline)) {
          await pumpEventQueue();
        }

        expect(await staleTake.exists(), isFalse);
        final updatedRow = await db.craftEntryDao.getById('entry-stale');
        expect(updatedRow!.lastTakePath, isNull);
        expect(
          enqueued,
          contains((
            SyncEntityType.craftEntry,
            'entry-stale',
            SyncAction.delete,
          )),
        );
      },
    );

    test(
      'persisted tombstone younger than 5s without a live timer is recovered on sign-in sweep',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_young_tombstone_',
        );
        addTearDown(() => deleteTempDir(root));
        final originalPathProvider = PathProviderPlatform.instance;
        PathProviderPlatform.instance = TestPathProvider(root.path);
        addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

        final recentTake =
            File(
                p.join(root.path, 'craft_takes', 'u1', 'craft_echo_recent.wav'),
              )
              ..parent.createSync(recursive: true)
              ..writeAsBytesSync(buildPcm16Wav(const [50, -50]));
        final recentRow = craftEchoEntry('entry-recent').copyWith(
          lastTakePath: recentTake.path,
          lastAssessmentVariant: CraftVariant.natural,
        );
        await db.craftEntryDao.insertRow(recentRow.toRow());
        await db.craftEntryDao.markTombstone(
          'entry-recent',
          deletedAt: DateTime.now().toUtc().subtract(
            const Duration(seconds: 1),
          ),
        );

        final auth = newMutableCraftAuth();
        final enqueued = <(SyncEntityType, String, SyncAction)>[];
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            authCtrlProvider.overrideWith(() => auth),
            appPreferencesCtrlProvider.overrideWith(newCraftAppPrefs),
            craftPreferencesCtrlProvider.overrideWith(StubCraftPrefs.new),
            craftAiApiProvider.overrideWithValue(FakeCraftAiApi()),
            craftEntriesApiProvider.overrideWithValue(FakeCraftEntriesApi()),
            syncEnqueueProvider.overrideWithValue((type, id, action) async {
              enqueued.add((type, id, action));
            }),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        container.read(craftEntriesControllerProvider);

        final deadline = DateTime.now().add(const Duration(seconds: 5));
        while (await recentTake.exists() && DateTime.now().isBefore(deadline)) {
          await pumpEventQueue();
        }

        expect(await recentTake.exists(), isFalse);
        final updatedRow = await db.craftEntryDao.getById('entry-recent');
        expect(updatedRow!.lastTakePath, isNull);
        expect(
          enqueued,
          contains((
            SyncEntityType.craftEntry,
            'entry-recent',
            SyncAction.delete,
          )),
        );
      },
    );
  });
}
