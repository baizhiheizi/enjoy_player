/// Drift table: audio media (aligned with weapp Dexie `audios`).
library;

import 'package:drift/drift.dart';

import 'media_core_columns.dart';
import 'sync_metadata.dart';

@TableIndex(name: 'idx_audios_local_uri', columns: {#localUri})
@TableIndex(name: 'idx_audios_md5', columns: {#md5})
@TableIndex(name: 'idx_audios_updated_at', columns: {#updatedAt})
@TableIndex(name: 'idx_audios_provider', columns: {#provider})
@DataClassName('AudioRow')
class Audios extends Table with MediaCoreColumns, SyncMetadataColumns {
  @override
  String get tableName => 'audios';

  TextColumn get aid => text()();
  TextColumn get translationKey => text().nullable()();
  TextColumn get sourceText => text().nullable()();
  TextColumn get voice => text().nullable()();
}
