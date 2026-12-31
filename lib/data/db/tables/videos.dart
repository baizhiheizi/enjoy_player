/// Drift table: video media (aligned with weapp Dexie `videos`).
library;

import 'package:drift/drift.dart';

import 'package:enjoy_player/data/db/tables/media_core_columns.dart';
import 'package:enjoy_player/data/db/tables/sync_metadata.dart';

@TableIndex(name: 'idx_videos_provider_vid', columns: {#provider, #vid})
@TableIndex(name: 'idx_videos_local_uri', columns: {#localUri})
@TableIndex(
  name: 'idx_videos_updated_at',
  columns: {IndexedColumn(#updatedAt, orderBy: OrderingMode.desc)},
)
@TableIndex(
  name: 'idx_videos_created_at',
  columns: {IndexedColumn(#createdAt, orderBy: OrderingMode.desc)},
)
@TableIndex(
  name: 'idx_videos_provider_updated_created',
  columns: {
    #provider,
    IndexedColumn(#updatedAt, orderBy: OrderingMode.desc),
    IndexedColumn(#createdAt, orderBy: OrderingMode.desc),
  },
)
@DataClassName('VideoRow')
class Videos extends Table with MediaCoreColumns, SyncMetadataColumns {
  @override
  String get tableName => 'videos';

  TextColumn get vid => text()();
}
