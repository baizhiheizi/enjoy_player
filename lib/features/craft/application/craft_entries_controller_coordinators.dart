part of 'craft_entries_controller.dart';

extension _CraftEntriesCoordinators on CraftEntriesController {
  CraftTakeStore get _takeStore => _takes ??= CraftTakeStore(
    scope: CraftTakeScope(
      isMounted: () => _ref.mounted,
      readCurrentUserId: _currentUserId,
      readDatabase: () => _ref.read(appDatabaseProvider),
      hasPendingTombstoneTimer: (id) =>
          _tombstoneCoordinator.hasPendingTimer(id),
      recoverPendingTombstones: _recoverPendingTombstones,
    ),
  );

  CraftTakePlaybackCoordinator get _takePlaybackCoordinator =>
      _takePlayback ??= CraftTakePlaybackCoordinator(
        scope: CraftTakePlaybackScope(
          isMounted: () => _ref.mounted,
          readCurrentUserId: _currentUserId,
          readState: () => _state,
          updateState: _applyStatePatch,
          readPreviewPlayer: () => _ref.read(recordingPreviewPlayerProvider),
          stopPlayback: stopPlayback,
          focusEntry: focusEntry,
          readKnownEntry: (id) => _knownEntries[id],
        ),
      );

  CraftVoiceCaptureCoordinator get _voiceCaptureCoordinator =>
      _voiceCaptures ??= CraftVoiceCaptureCoordinator(
        scope: CraftVoiceCaptureScope(
          isMounted: () => _ref.mounted,
          readCurrentUserId: _currentUserId,
          readState: () => _state,
          updateState: _applyStatePatch,
          publishCaptureAmplitude: _publishCaptureAmplitude,
          syncCaptureActive: _syncCaptureActive,
          newCaptureChannel: _newCaptureChannel,
          readTimerFactory: () => voiceCaptureLimitTimerFactory,
          stopPlayback: stopPlayback,
          stopTakePreview: () => _takePlaybackCoordinator.stop(),
          submitVoiceStream: _submitVoiceStream,
          isStoppingEcho: () => _miniEchoCoordinator.isStoppingEcho,
        ),
      );

  CraftMiniEchoCoordinator get _miniEchoCoordinator =>
      _miniEcho ??= CraftMiniEchoCoordinator(
        scope: CraftMiniEchoScope(
          isMounted: () => _ref.mounted,
          readCurrentUserId: _currentUserId,
          readState: () => _state,
          updateState: _applyStatePatch,
          syncCaptureActive: _syncCaptureActive,
          newCaptureChannel: _newCaptureChannel,
          stopPlayback: stopPlayback,
          stopTakePreview: () => _takePlaybackCoordinator.stop(),
          retainTake: _takeStore.retainEchoTake,
          readAssessmentService: () => _ref.read(assessmentServiceProvider),
          readDatabase: () => _ref.read(appDatabaseProvider),
          enqueueSync: (type, id, action) =>
              _ref.read(syncEnqueueProvider)(type, id, action),
          focusEntry: focusEntry,
          readKnownEntry: (id) => _knownEntries[id],
          updateKnownEntry: (entry) =>
              _knownEntries = {..._knownEntries, entry.id: entry},
          isStoppingVoice: () => _voiceCaptureCoordinator.isStoppingVoice,
        ),
      );

  CraftSseStreamRunner get _sseRunner => _streamRunner ??= CraftSseStreamRunner(
    scope: CraftSseStreamScope(
      isMounted: () => _ref.mounted,
      readCurrentUserId: _currentUserId,
      readState: () => _state,
      updateState: _applyStatePatch,
      onStreamDone: _persistStreamDone,
    ),
  );

  CraftEntryTombstoneCoordinator get _tombstoneCoordinator =>
      _tombstones ??= CraftEntryTombstoneCoordinator(
        markTombstone: (id) =>
            _ref.read(appDatabaseProvider).craftEntryDao.markTombstone(id),
        restoreTombstone: (id) =>
            _ref.read(appDatabaseProvider).craftEntryDao.restoreTombstone(id),
        enqueueDelete: (id) async {
          if (!_ref.mounted) return;
          await _ref.read(syncEnqueueProvider)(
            SyncEntityType.craftEntry,
            id,
            SyncAction.delete,
          );
        },
        timerFactory: (duration, callback) =>
            tombstoneTimerFactory(duration, callback),
        onDeleteFinalized: _takeStore.deleteRetainedTakeFile,
      );

  CraftCaptureSession _newCaptureChannel() => CraftCaptureSession(
    micFactory: _ref.read(micCaptureSessionFactoryProvider),
    resolveDevice: () =>
        _ref.read(recordingInputDeviceCtrlProvider).valueOrNull?.selectedDevice,
  );

  CraftEntryPlaybackCoordinator get _playbackCoordinator =>
      _playback ??= CraftEntryPlaybackCoordinator(scope: _playbackScope());

  CraftPlaybackScope _playbackScope() => CraftPlaybackScope(
    isMounted: () => _ref.mounted,
    readSelectedVoiceId: () => _state.selectedVoiceId,
    readActiveVoice: () => _state.activeVoice,
    readPlayingEntryId: () => _state.playingEntryId,
    readPlayingSpeed: () => _state.playingSpeed,
    updateState: _applyStatePatch,
    readEntriesApi: () => _ref.read(craftEntriesApiProvider),
    readAudioCache: () => _ref.read(craftAudioCacheProvider),
    readEngineFactory: () => _ref.read(craftCardAudioEngineFactoryProvider),
    readDatabase: () => _ref.read(appDatabaseProvider),
    enqueueSync: (type, id, action) =>
        _ref.read(syncEnqueueProvider)(type, id, action),
    readAlignEntry: () => _ref.read(craftEntryAlignmentRunnerProvider),
    beforePlay: () => _takePlaybackCoordinator.stop(),
  );
}
