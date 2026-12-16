import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/media_registry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'BulkPkRowsMixin and MediaLibraryProjection handle >999 IDs via chunking',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);

      final ts = DateTime.utc(2026, 6, 1);
      final rows = List.generate(
        1100,
        (i) => AudioRow(
          id: 'aud-$i',
          aid: 'aid-$i',
          provider: 'user',
          title: 'Audio $i',
          description: null,
          thumbnailUrl: null,
          durationSeconds: 10,
          language: 'en',
          translationKey: null,
          sourceText: null,
          voice: null,
          source: null,
          localUri: null,
          localMtimeMs: null,
          bookmarkData: null,
          md5: null,
          size: null,
          mediaUrl: null,
          syncStatus: null,
          serverUpdatedAt: null,
          createdAt: ts,
          updatedAt: ts,
        ),
      );
      await db.audioDao.upsertRows(rows);

      final ids = [for (final r in rows) r.id];
      final fetched = await db.audioDao.getManyByIds(ids);
      expect(fetched.length, 1100);
      expect(fetched['aud-1099']?.title, 'Audio 1099');

      final watched = await MediaRegistry(db).watchByIds(ids.toSet()).first;
      expect(watched.length, 1100);

      await db.audioDao.deleteManyByIds(ids);
      final afterDelete = await db.audioDao.getManyByIds(ids);
      expect(afterDelete, isEmpty);
    },
  );
}
