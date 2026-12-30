// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'youtube_feed_entry_dao.dart';

// ignore_for_file: type=lint
mixin _$YoutubeFeedEntryDaoMixin on DatabaseAccessor<AppDatabase> {
  $YoutubeFeedEntriesTable get youtubeFeedEntries =>
      attachedDatabase.youtubeFeedEntries;
  YoutubeFeedEntryDaoManager get managers => YoutubeFeedEntryDaoManager(this);
}

class YoutubeFeedEntryDaoManager {
  final _$YoutubeFeedEntryDaoMixin _db;
  YoutubeFeedEntryDaoManager(this._db);
  $$YoutubeFeedEntriesTableTableManager get youtubeFeedEntries =>
      $$YoutubeFeedEntriesTableTableManager(
        _db.attachedDatabase,
        _db.youtubeFeedEntries,
      );
}
