// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'ai_cache_dao.dart';

// ignore_for_file: type=lint
mixin _$AiCacheDaoMixin on DatabaseAccessor<AppDatabase> {
  $AiCacheTable get aiCache => attachedDatabase.aiCache;
  AiCacheDaoManager get managers => AiCacheDaoManager(this);
}

class AiCacheDaoManager {
  final _$AiCacheDaoMixin _db;
  AiCacheDaoManager(this._db);
  $$AiCacheTableTableManager get aiCache =>
      $$AiCacheTableTableManager(_db.attachedDatabase, _db.aiCache);
}
