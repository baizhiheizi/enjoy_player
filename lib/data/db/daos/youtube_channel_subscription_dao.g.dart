// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'youtube_channel_subscription_dao.dart';

// ignore_for_file: type=lint
mixin _$YoutubeChannelSubscriptionDaoMixin on DatabaseAccessor<AppDatabase> {
  $YoutubeChannelSubscriptionsTable get youtubeChannelSubscriptions =>
      attachedDatabase.youtubeChannelSubscriptions;
  YoutubeChannelSubscriptionDaoManager get managers =>
      YoutubeChannelSubscriptionDaoManager(this);
}

class YoutubeChannelSubscriptionDaoManager {
  final _$YoutubeChannelSubscriptionDaoMixin _db;
  YoutubeChannelSubscriptionDaoManager(this._db);
  $$YoutubeChannelSubscriptionsTableTableManager
  get youtubeChannelSubscriptions =>
      $$YoutubeChannelSubscriptionsTableTableManager(
        _db.attachedDatabase,
        _db.youtubeChannelSubscriptions,
      );
}
