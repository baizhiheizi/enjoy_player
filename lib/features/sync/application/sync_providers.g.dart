// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(syncQueueRepository)
final syncQueueRepositoryProvider = SyncQueueRepositoryProvider._();

final class SyncQueueRepositoryProvider
    extends
        $FunctionalProvider<
          SyncQueueRepository,
          SyncQueueRepository,
          SyncQueueRepository
        >
    with $Provider<SyncQueueRepository> {
  SyncQueueRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'syncQueueRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$syncQueueRepositoryHash();

  @$internal
  @override
  $ProviderElement<SyncQueueRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  SyncQueueRepository create(Ref ref) {
    return syncQueueRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SyncQueueRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SyncQueueRepository>(value),
    );
  }
}

String _$syncQueueRepositoryHash() =>
    r'13004c01d63849f75b9590e23f906e1432377d69';

@ProviderFor(syncLastFullSyncAt)
final syncLastFullSyncAtProvider = SyncLastFullSyncAtProvider._();

final class SyncLastFullSyncAtProvider
    extends $FunctionalProvider<AsyncValue<String?>, String?, FutureOr<String?>>
    with $FutureModifier<String?>, $FutureProvider<String?> {
  SyncLastFullSyncAtProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'syncLastFullSyncAtProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$syncLastFullSyncAtHash();

  @$internal
  @override
  $FutureProviderElement<String?> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<String?> create(Ref ref) {
    return syncLastFullSyncAt(ref);
  }
}

String _$syncLastFullSyncAtHash() =>
    r'b4ca4fa9eab604f6c048eaff6d1203bafeaa075c';

@ProviderFor(syncQueueSnapshot)
final syncQueueSnapshotProvider = SyncQueueSnapshotProvider._();

final class SyncQueueSnapshotProvider
    extends
        $FunctionalProvider<
          AsyncValue<SyncQueueSnapshot>,
          SyncQueueSnapshot,
          Stream<SyncQueueSnapshot>
        >
    with
        $FutureModifier<SyncQueueSnapshot>,
        $StreamProvider<SyncQueueSnapshot> {
  SyncQueueSnapshotProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'syncQueueSnapshotProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$syncQueueSnapshotHash();

  @$internal
  @override
  $StreamProviderElement<SyncQueueSnapshot> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<SyncQueueSnapshot> create(Ref ref) {
    return syncQueueSnapshot(ref);
  }
}

String _$syncQueueSnapshotHash() => r'5ede11836c23ec6d20d98d65e86216d6a3f67445';

@ProviderFor(craftAudioCloudUploader)
final craftAudioCloudUploaderProvider = CraftAudioCloudUploaderProvider._();

final class CraftAudioCloudUploaderProvider
    extends
        $FunctionalProvider<
          CraftAudioBlobUploader?,
          CraftAudioBlobUploader?,
          CraftAudioBlobUploader?
        >
    with $Provider<CraftAudioBlobUploader?> {
  CraftAudioCloudUploaderProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'craftAudioCloudUploaderProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$craftAudioCloudUploaderHash();

  @$internal
  @override
  $ProviderElement<CraftAudioBlobUploader?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  CraftAudioBlobUploader? create(Ref ref) {
    return craftAudioCloudUploader(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CraftAudioBlobUploader? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CraftAudioBlobUploader?>(value),
    );
  }
}

String _$craftAudioCloudUploaderHash() =>
    r'ba71a6ea168d0c80fcd9ea9138d3d35c2bdeee77';

@ProviderFor(syncUploadService)
final syncUploadServiceProvider = SyncUploadServiceProvider._();

final class SyncUploadServiceProvider
    extends
        $FunctionalProvider<
          SyncUploadService,
          SyncUploadService,
          SyncUploadService
        >
    with $Provider<SyncUploadService> {
  SyncUploadServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'syncUploadServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$syncUploadServiceHash();

  @$internal
  @override
  $ProviderElement<SyncUploadService> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  SyncUploadService create(Ref ref) {
    return syncUploadService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SyncUploadService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SyncUploadService>(value),
    );
  }
}

String _$syncUploadServiceHash() => r'ed48cded634ebd013a8133d1203737c35d08c9b4';

@ProviderFor(syncDownloadService)
final syncDownloadServiceProvider = SyncDownloadServiceProvider._();

final class SyncDownloadServiceProvider
    extends
        $FunctionalProvider<
          SyncDownloadService,
          SyncDownloadService,
          SyncDownloadService
        >
    with $Provider<SyncDownloadService> {
  SyncDownloadServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'syncDownloadServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$syncDownloadServiceHash();

  @$internal
  @override
  $ProviderElement<SyncDownloadService> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  SyncDownloadService create(Ref ref) {
    return syncDownloadService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SyncDownloadService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SyncDownloadService>(value),
    );
  }
}

String _$syncDownloadServiceHash() =>
    r'2a6ef8f459563dba06e74f297c9ec921225000eb';

@ProviderFor(recordingTargetSyncService)
final recordingTargetSyncServiceProvider =
    RecordingTargetSyncServiceProvider._();

final class RecordingTargetSyncServiceProvider
    extends
        $FunctionalProvider<
          RecordingTargetSyncService,
          RecordingTargetSyncService,
          RecordingTargetSyncService
        >
    with $Provider<RecordingTargetSyncService> {
  RecordingTargetSyncServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'recordingTargetSyncServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$recordingTargetSyncServiceHash();

  @$internal
  @override
  $ProviderElement<RecordingTargetSyncService> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  RecordingTargetSyncService create(Ref ref) {
    return recordingTargetSyncService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RecordingTargetSyncService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RecordingTargetSyncService>(value),
    );
  }
}

String _$recordingTargetSyncServiceHash() =>
    r'd596b59f534f9b57dc71eb94ac8340ca361a2514';

@ProviderFor(syncEngine)
final syncEngineProvider = SyncEngineProvider._();

final class SyncEngineProvider
    extends $FunctionalProvider<SyncEngine, SyncEngine, SyncEngine>
    with $Provider<SyncEngine> {
  SyncEngineProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'syncEngineProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$syncEngineHash();

  @$internal
  @override
  $ProviderElement<SyncEngine> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  SyncEngine create(Ref ref) {
    return syncEngine(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SyncEngine value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SyncEngine>(value),
    );
  }
}

String _$syncEngineHash() => r'fb86da1ad36523cc33b0b635b831788f811bb514';

@ProviderFor(syncEnqueue)
final syncEnqueueProvider = SyncEnqueueProvider._();

final class SyncEnqueueProvider
    extends $FunctionalProvider<SyncEnqueueFn, SyncEnqueueFn, SyncEnqueueFn>
    with $Provider<SyncEnqueueFn> {
  SyncEnqueueProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'syncEnqueueProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$syncEnqueueHash();

  @$internal
  @override
  $ProviderElement<SyncEnqueueFn> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  SyncEnqueueFn create(Ref ref) {
    return syncEnqueue(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SyncEnqueueFn value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SyncEnqueueFn>(value),
    );
  }
}

String _$syncEnqueueHash() => r'828d8bec4c564e653e7812646bba1b8ac4c0c0c8';
