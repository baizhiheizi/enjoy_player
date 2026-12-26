// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'discover_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(youtubeFeedClient)
final youtubeFeedClientProvider = YoutubeFeedClientProvider._();

final class YoutubeFeedClientProvider
    extends
        $FunctionalProvider<
          YoutubeFeedClient,
          YoutubeFeedClient,
          YoutubeFeedClient
        >
    with $Provider<YoutubeFeedClient> {
  YoutubeFeedClientProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'youtubeFeedClientProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$youtubeFeedClientHash();

  @$internal
  @override
  $ProviderElement<YoutubeFeedClient> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  YoutubeFeedClient create(Ref ref) {
    return youtubeFeedClient(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(YoutubeFeedClient value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<YoutubeFeedClient>(value),
    );
  }
}

String _$youtubeFeedClientHash() => r'd28aca6b39b2bc326064de722e03ac2b2602dea8';

/// The library dependency is a constructor argument (issue #764 candidate 6),
/// not a later `bindLibraryRepository` call: a runtime rebind is invisible to
/// in-flight subscribers and left the repository in a half-wired state until
/// something happened to call it.

@ProviderFor(discoverRepository)
final discoverRepositoryProvider = DiscoverRepositoryProvider._();

/// The library dependency is a constructor argument (issue #764 candidate 6),
/// not a later `bindLibraryRepository` call: a runtime rebind is invisible to
/// in-flight subscribers and left the repository in a half-wired state until
/// something happened to call it.

final class DiscoverRepositoryProvider
    extends
        $FunctionalProvider<
          DiscoverRepository,
          DiscoverRepository,
          DiscoverRepository
        >
    with $Provider<DiscoverRepository> {
  /// The library dependency is a constructor argument (issue #764 candidate 6),
  /// not a later `bindLibraryRepository` call: a runtime rebind is invisible to
  /// in-flight subscribers and left the repository in a half-wired state until
  /// something happened to call it.
  DiscoverRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'discoverRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$discoverRepositoryHash();

  @$internal
  @override
  $ProviderElement<DiscoverRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  DiscoverRepository create(Ref ref) {
    return discoverRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DiscoverRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DiscoverRepository>(value),
    );
  }
}

String _$discoverRepositoryHash() =>
    r'b4bf8bf8fa5a80cc0cd216e10632a985f09487ab';

@ProviderFor(recommendedChannels)
final recommendedChannelsProvider = RecommendedChannelsProvider._();

final class RecommendedChannelsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<RecommendedChannel>>,
          List<RecommendedChannel>,
          FutureOr<List<RecommendedChannel>>
        >
    with
        $FutureModifier<List<RecommendedChannel>>,
        $FutureProvider<List<RecommendedChannel>> {
  RecommendedChannelsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'recommendedChannelsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$recommendedChannelsHash();

  @$internal
  @override
  $FutureProviderElement<List<RecommendedChannel>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<RecommendedChannel>> create(Ref ref) {
    return recommendedChannels(ref);
  }
}

String _$recommendedChannelsHash() =>
    r'7490234ebc0cf57d8766c20be2fb4e0caa946509';

/// When false, recommended channels are filtered to the user's focus learning language.

@ProviderFor(DiscoverRecommendedShowAllLanguages)
final discoverRecommendedShowAllLanguagesProvider =
    DiscoverRecommendedShowAllLanguagesProvider._();

/// When false, recommended channels are filtered to the user's focus learning language.
final class DiscoverRecommendedShowAllLanguagesProvider
    extends $NotifierProvider<DiscoverRecommendedShowAllLanguages, bool> {
  /// When false, recommended channels are filtered to the user's focus learning language.
  DiscoverRecommendedShowAllLanguagesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'discoverRecommendedShowAllLanguagesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() =>
      _$discoverRecommendedShowAllLanguagesHash();

  @$internal
  @override
  DiscoverRecommendedShowAllLanguages create() =>
      DiscoverRecommendedShowAllLanguages();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$discoverRecommendedShowAllLanguagesHash() =>
    r'eb8a9ae4970137b1b8863d44923e41eab4389979';

/// When false, recommended channels are filtered to the user's focus learning language.

abstract class _$DiscoverRecommendedShowAllLanguages extends $Notifier<bool> {
  bool build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<bool, bool>,
              bool,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

@ProviderFor(filteredRecommendedChannels)
final filteredRecommendedChannelsProvider =
    FilteredRecommendedChannelsProvider._();

final class FilteredRecommendedChannelsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<RecommendedChannel>>,
          List<RecommendedChannel>,
          FutureOr<List<RecommendedChannel>>
        >
    with
        $FutureModifier<List<RecommendedChannel>>,
        $FutureProvider<List<RecommendedChannel>> {
  FilteredRecommendedChannelsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'filteredRecommendedChannelsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$filteredRecommendedChannelsHash();

  @$internal
  @override
  $FutureProviderElement<List<RecommendedChannel>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<RecommendedChannel>> create(Ref ref) {
    return filteredRecommendedChannels(ref);
  }
}

String _$filteredRecommendedChannelsHash() =>
    r'43e90de76e2b7962f8ef7dd1b493cad51e653af7';

@ProviderFor(discoverSubscriptions)
final discoverSubscriptionsProvider = DiscoverSubscriptionsProvider._();

final class DiscoverSubscriptionsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<DiscoverChannel>>,
          List<DiscoverChannel>,
          Stream<List<DiscoverChannel>>
        >
    with
        $FutureModifier<List<DiscoverChannel>>,
        $StreamProvider<List<DiscoverChannel>> {
  DiscoverSubscriptionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'discoverSubscriptionsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$discoverSubscriptionsHash();

  @$internal
  @override
  $StreamProviderElement<List<DiscoverChannel>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<DiscoverChannel>> create(Ref ref) {
    return discoverSubscriptions(ref);
  }
}

String _$discoverSubscriptionsHash() =>
    r'30c532b4d8eb38cd4f39d8efe3333d6b41ce5ce4';

/// The Discover feed with library membership and channel display fields
/// already resolved.
///
/// Tiles render this instead of probing per item; after "add to library" the
/// membership arrives through the registry stream, so the manual
/// `ref.invalidate` the tile used to carry is gone (issue #764 candidate 6).

@ProviderFor(discoverFeedItems)
final discoverFeedItemsProvider = DiscoverFeedItemsProvider._();

/// The Discover feed with library membership and channel display fields
/// already resolved.
///
/// Tiles render this instead of probing per item; after "add to library" the
/// membership arrives through the registry stream, so the manual
/// `ref.invalidate` the tile used to carry is gone (issue #764 candidate 6).

final class DiscoverFeedItemsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<DiscoverFeedItem>>,
          List<DiscoverFeedItem>,
          Stream<List<DiscoverFeedItem>>
        >
    with
        $FutureModifier<List<DiscoverFeedItem>>,
        $StreamProvider<List<DiscoverFeedItem>> {
  /// The Discover feed with library membership and channel display fields
  /// already resolved.
  ///
  /// Tiles render this instead of probing per item; after "add to library" the
  /// membership arrives through the registry stream, so the manual
  /// `ref.invalidate` the tile used to carry is gone (issue #764 candidate 6).
  DiscoverFeedItemsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'discoverFeedItemsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$discoverFeedItemsHash();

  @$internal
  @override
  $StreamProviderElement<List<DiscoverFeedItem>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<DiscoverFeedItem>> create(Ref ref) {
    return discoverFeedItems(ref);
  }
}

String _$discoverFeedItemsHash() => r'188545e931bdc73070a19fc1b226b9fe5cb5374b';

/// Channel feed with library membership and channel display fields already
/// resolved — the same join as [discoverFeedItemsProvider], so a
/// single-channel view gets membership without falling back to per-tile
/// probes.

@ProviderFor(discoverChannelFeedItems)
final discoverChannelFeedItemsProvider = DiscoverChannelFeedItemsFamily._();

/// Channel feed with library membership and channel display fields already
/// resolved — the same join as [discoverFeedItemsProvider], so a
/// single-channel view gets membership without falling back to per-tile
/// probes.

final class DiscoverChannelFeedItemsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<DiscoverFeedItem>>,
          List<DiscoverFeedItem>,
          Stream<List<DiscoverFeedItem>>
        >
    with
        $FutureModifier<List<DiscoverFeedItem>>,
        $StreamProvider<List<DiscoverFeedItem>> {
  /// Channel feed with library membership and channel display fields already
  /// resolved — the same join as [discoverFeedItemsProvider], so a
  /// single-channel view gets membership without falling back to per-tile
  /// probes.
  DiscoverChannelFeedItemsProvider._({
    required DiscoverChannelFeedItemsFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'discoverChannelFeedItemsProvider',
         isAutoDispose: false,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$discoverChannelFeedItemsHash();

  @override
  String toString() {
    return r'discoverChannelFeedItemsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<List<DiscoverFeedItem>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<DiscoverFeedItem>> create(Ref ref) {
    final argument = this.argument as String;
    return discoverChannelFeedItems(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is DiscoverChannelFeedItemsProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$discoverChannelFeedItemsHash() =>
    r'aab7243418e681d88bae5c01b1ff23db67264e7d';

/// Channel feed with library membership and channel display fields already
/// resolved — the same join as [discoverFeedItemsProvider], so a
/// single-channel view gets membership without falling back to per-tile
/// probes.

final class DiscoverChannelFeedItemsFamily extends $Family
    with $FunctionalFamilyOverride<Stream<List<DiscoverFeedItem>>, String> {
  DiscoverChannelFeedItemsFamily._()
    : super(
        retry: null,
        name: r'discoverChannelFeedItemsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: false,
      );

  /// Channel feed with library membership and channel display fields already
  /// resolved — the same join as [discoverFeedItemsProvider], so a
  /// single-channel view gets membership without falling back to per-tile
  /// probes.

  DiscoverChannelFeedItemsProvider call(String channelId) =>
      DiscoverChannelFeedItemsProvider._(argument: channelId, from: this);

  @override
  String toString() => r'discoverChannelFeedItemsProvider';
}

/// Active Discover feed filter: `null` = all subscribed channels, else one channel.

@ProviderFor(DiscoverSelectedChannel)
final discoverSelectedChannelProvider = DiscoverSelectedChannelProvider._();

/// Active Discover feed filter: `null` = all subscribed channels, else one channel.
final class DiscoverSelectedChannelProvider
    extends $NotifierProvider<DiscoverSelectedChannel, String?> {
  /// Active Discover feed filter: `null` = all subscribed channels, else one channel.
  DiscoverSelectedChannelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'discoverSelectedChannelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$discoverSelectedChannelHash();

  @$internal
  @override
  DiscoverSelectedChannel create() => DiscoverSelectedChannel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String?>(value),
    );
  }
}

String _$discoverSelectedChannelHash() =>
    r'84d965d14d0532158236cfa8ed0a62386dfe9296';

/// Active Discover feed filter: `null` = all subscribed channels, else one channel.

abstract class _$DiscoverSelectedChannel extends $Notifier<String?> {
  String? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<String?, String?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<String?, String?>,
              String?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// Channel profile photo for recommended row: subscription avatar, bundled
/// URL, then a one-time fetch from the public channel page.

@ProviderFor(recommendedChannelAvatar)
final recommendedChannelAvatarProvider = RecommendedChannelAvatarFamily._();

/// Channel profile photo for recommended row: subscription avatar, bundled
/// URL, then a one-time fetch from the public channel page.

final class RecommendedChannelAvatarProvider
    extends $FunctionalProvider<AsyncValue<String?>, String?, FutureOr<String?>>
    with $FutureModifier<String?>, $FutureProvider<String?> {
  /// Channel profile photo for recommended row: subscription avatar, bundled
  /// URL, then a one-time fetch from the public channel page.
  RecommendedChannelAvatarProvider._({
    required RecommendedChannelAvatarFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'recommendedChannelAvatarProvider',
         isAutoDispose: false,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$recommendedChannelAvatarHash();

  @override
  String toString() {
    return r'recommendedChannelAvatarProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<String?> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<String?> create(Ref ref) {
    final argument = this.argument as String;
    return recommendedChannelAvatar(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is RecommendedChannelAvatarProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$recommendedChannelAvatarHash() =>
    r'40e2d87e8dba8785f76aa63fcd5516ace5abcbf2';

/// Channel profile photo for recommended row: subscription avatar, bundled
/// URL, then a one-time fetch from the public channel page.

final class RecommendedChannelAvatarFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<String?>, String> {
  RecommendedChannelAvatarFamily._()
    : super(
        retry: null,
        name: r'recommendedChannelAvatarProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: false,
      );

  /// Channel profile photo for recommended row: subscription avatar, bundled
  /// URL, then a one-time fetch from the public channel page.

  RecommendedChannelAvatarProvider call(String channelId) =>
      RecommendedChannelAvatarProvider._(argument: channelId, from: this);

  @override
  String toString() => r'recommendedChannelAvatarProvider';
}

@ProviderFor(DiscoverRefreshState)
final discoverRefreshStateProvider = DiscoverRefreshStateProvider._();

final class DiscoverRefreshStateProvider
    extends $NotifierProvider<DiscoverRefreshState, bool> {
  DiscoverRefreshStateProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'discoverRefreshStateProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$discoverRefreshStateHash();

  @$internal
  @override
  DiscoverRefreshState create() => DiscoverRefreshState();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$discoverRefreshStateHash() =>
    r'2db94f83eb32dc36c15fe760f76ae5016557a942';

abstract class _$DiscoverRefreshState extends $Notifier<bool> {
  bool build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<bool, bool>,
              bool,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

@ProviderFor(DiscoverFeedRefreshScheduler)
final discoverFeedRefreshSchedulerProvider =
    DiscoverFeedRefreshSchedulerProvider._();

final class DiscoverFeedRefreshSchedulerProvider
    extends $NotifierProvider<DiscoverFeedRefreshScheduler, int> {
  DiscoverFeedRefreshSchedulerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'discoverFeedRefreshSchedulerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$discoverFeedRefreshSchedulerHash();

  @$internal
  @override
  DiscoverFeedRefreshScheduler create() => DiscoverFeedRefreshScheduler();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int>(value),
    );
  }
}

String _$discoverFeedRefreshSchedulerHash() =>
    r'32d18862fc0c280a7c50f583221294b27353805a';

abstract class _$DiscoverFeedRefreshScheduler extends $Notifier<int> {
  int build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<int, int>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<int, int>,
              int,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
