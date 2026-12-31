/// Drift table: audio media (aligned with weapp Dexie `audios`).
library;

import 'package:drift/drift.dart';

import 'package:enjoy_player/data/db/tables/media_core_columns.dart';
import 'package:enjoy_player/data/db/tables/sync_metadata.dart';

@TableIndex(name: 'idx_audios_local_uri', columns: {#localUri})
@TableIndex(name: 'idx_audios_md5', columns: {#md5})
@TableIndex(
  name: 'idx_audios_updated_at',
  columns: {IndexedColumn(#updatedAt, orderBy: OrderingMode.desc)},
)
@TableIndex(name: 'idx_audios_provider', columns: {#provider})
@TableIndex(
  name: 'idx_audios_created_at',
  columns: {IndexedColumn(#createdAt, orderBy: OrderingMode.desc)},
)
@TableIndex(
  name: 'idx_audios_provider_updated_created',
  columns: {
    #provider,
    IndexedColumn(#updatedAt, orderBy: OrderingMode.desc),
    IndexedColumn(#createdAt, orderBy: OrderingMode.desc),
  },
)
@DataClassName('AudioRow')
class Audios extends Table with MediaCoreColumns, SyncMetadataColumns {
  @override
  String get tableName => 'audios';

  TextColumn get aid => text()();
  TextColumn get translationKey => text().nullable()();
  TextColumn get sourceText => text().nullable()();
  TextColumn get voice => text().nullable()();
}
