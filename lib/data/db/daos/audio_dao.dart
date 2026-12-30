import 'package:drift/drift.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/bulk_pk_rows_mixin.dart';
import 'package:enjoy_player/data/db/media_library_projection.dart';
import 'package:enjoy_player/data/db/media_row_writes_mixin.dart';
import 'package:enjoy_player/data/db/tables/audios.dart';

part 'audio_dao.g.dart';

@DriftAccessor(tables: [Audios])
class AudioDao extends DatabaseAccessor<AppDatabase>
    with
        _$AudioDaoMixin,
        BulkPkRowsMixin<AppDatabase, AudioRow>,
        MediaLibraryProjection<AppDatabase>,
        MediaRowWritesMixin<AppDatabase, AudioRow> {
  AudioDao(super.db);

  @override
  TableInfo<Table, AudioRow> get bulkPkTable => audios;

  @override
  String Function(AudioRow row) get bulkPkRowId =>
      (row) => row.id;

  @override
  TableInfo<Table, dynamic> get mediaLibraryTable => audios;

  @override
  GeneratedColumn<String> get mediaLibraryContentHash => audios.aid;

  @override
  TableInfo<Table, AudioRow> get mediaRowTable => audios;

  Future<AudioRow?> getByMd5(String md5) =>
      (select(audios)..where((t) => t.md5.equals(md5))).getSingleOrNull();

  /// Clears Craft provenance (`provider = 'craft'` → `'user'`) and bumps
  /// `updated_at`, returning `true` when a matching Craft row was updated.
  Future<bool> clearCraftProvenance(String id) async {
    final affected =
        await (update(
          audios,
        )..where((t) => t.id.equals(id) & t.provider.equals('craft'))).write(
          AudiosCompanion(
            provider: const Value('user'),
            updatedAt: Value(DateTime.now()),
          ),
        );
    return affected == 1;
  }
}
