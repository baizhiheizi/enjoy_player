/// Inline "Play original" playback coordinator for Today's 5 minutes steps.
library;

import 'dart:async';
import 'dart:io';

import 'package:enjoy_player/core/audio/recording_preview_playback.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/routing/player_navigation.dart';
import 'package:enjoy_player/domain/player_launch_request.dart';
import 'package:enjoy_player/features/pronounce/application/pronounce_playback_controller.dart';
import 'package:enjoy_player/features/pronounce/domain/pronounce_target.dart';
import 'package:enjoy_player/features/sample/application/starter_sample_launcher.dart';
import 'package:enjoy_player/features/sample/domain/starter_sample.dart';
import 'package:enjoy_player/features/sample/presentation/starter_sample_actions.dart';
import 'package:enjoy_player/features/subscription/presentation/credits_failure_actions.dart';
import 'package:enjoy_player/features/today_five/domain/today_five_plan.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

final _log = logNamed('today5min');

/// Plays inline reference audio for a [TodayFiveItem]: bundled starter-sample
/// clip via [RecordingPreviewPlayback] when [TodayFiveItem.isSample], or
/// sentence pronunciation via [PronouncePlaybackController].
final class TodayFiveOriginalAudioPlayer {
  TodayFiveOriginalAudioPlayer({
    required this._pronounce,
    required this._readPronounceState,
    required this._readPreviewPlayer,
    required this._resolveCaptureDir,
    required this._loadSampleManifest,
    required this._loadSampleBytes,
    required this._onSampleStateChanged,
  });

  final PronouncePlaybackController _pronounce;
  final PronouncePlaybackState Function() _readPronounceState;
  final RecordingPreviewPlayback Function() _readPreviewPlayer;
  final Future<Directory> Function() _resolveCaptureDir;
  final Future<StarterSampleManifest> Function() _loadSampleManifest;
  final Future<List<int>> Function(StarterSampleManifest manifest)
  _loadSampleBytes;
  final void Function({required bool loading, required bool playing})
  _onSampleStateChanged;

  RecordingPreviewPlayback? _samplePreviewPlayer;
  StreamSubscription<bool>? _samplePreviewSub;
  String? _sampleAudioPath;
  PronounceTarget? _activePronounceTarget;
  int _gen = 0;
  bool _isLoadingSample = false;
  bool _isPlayingSample = false;
  bool _disposed = false;

  bool get isLoadingSample => _isLoadingSample;
  bool get isPlayingSample => _isPlayingSample;

  void _setSampleState({required bool loading, required bool playing}) {
    if (_disposed) return;
    if (_isLoadingSample == loading && _isPlayingSample == playing) return;
    _isLoadingSample = loading;
    _isPlayingSample = playing;
    _onSampleStateChanged(loading: loading, playing: playing);
  }

  Future<void> stopSample() async {
    _gen++;
    await _samplePreviewSub?.cancel();
    _samplePreviewSub = null;
    final wasActive = _isPlayingSample || _isLoadingSample;
    if (wasActive) {
      try {
        await _samplePreviewPlayer?.stop();
      } on Object catch (e, st) {
        _log.fine('sample original stop failed', e, st);
      }
    }
    _setSampleState(loading: false, playing: false);
  }

  Future<void> stopAll() async {
    await stopSample();
    if (_activePronounceTarget != null) {
      _activePronounceTarget = null;
      await _pronounce.stop();
    }
  }

  void dispose() {
    _disposed = true;
    _gen++;
    unawaited(_samplePreviewSub?.cancel());
    _samplePreviewSub = null;
    if (_isPlayingSample || _isLoadingSample) {
      unawaited(_samplePreviewPlayer?.stop());
    }
    _samplePreviewPlayer = null;
    if (_activePronounceTarget != null) {
      _activePronounceTarget = null;
      unawaited(_pronounce.stop());
    }
  }

  Future<String> _ensureSampleAudioPath() async {
    final existing = _sampleAudioPath;
    if (existing != null && File(existing).existsSync()) {
      return existing;
    }
    final dir = await _resolveCaptureDir();
    final manifest = await _loadSampleManifest();
    final ext = p.extension(manifest.audioAsset);
    final file = File(
      p.join(dir.path, 'today_five_sample${ext.isEmpty ? '.mp3' : ext}'),
    );
    if (!file.existsSync()) {
      final bytes = await _loadSampleBytes(manifest);
      await file.writeAsBytes(bytes, flush: true);
    }
    _sampleAudioPath = file.path;
    return file.path;
  }

  Future<void> toggle({
    required BuildContext context,
    required TodayFiveItem item,
    required String learningLang,
    required Future<void> Function() stopTakePreview,
  }) async {
    if (item.isSample) {
      if (_isLoadingSample || _isPlayingSample) {
        await stopSample();
        return;
      }
      await stopTakePreview();
      if (_activePronounceTarget != null) {
        _activePronounceTarget = null;
        await _pronounce.stop();
      }
      final gen = ++_gen;
      _setSampleState(loading: true, playing: false);
      try {
        final path = await _ensureSampleAudioPath();
        if (_disposed || gen != _gen) return;
        final preview = _samplePreviewPlayer ?? _readPreviewPlayer();
        _samplePreviewPlayer = preview;
        await _samplePreviewSub?.cancel();
        _samplePreviewSub = preview.playing.listen((playing) {
          if (_disposed || gen != _gen) return;
          _setSampleState(
            loading: !playing && _isLoadingSample,
            playing: playing,
          );
        });
        final start = item.startSec;
        final end = item.endSec;
        if (start != null && end != null && end > start) {
          await preview.playClip(
            path,
            Duration(milliseconds: (start * 1000).round()),
            Duration(milliseconds: (end * 1000).round()),
          );
        } else {
          await preview.play(path);
        }
        if (_disposed || gen != _gen) return;
        _setSampleState(loading: false, playing: true);
        return;
      } on Object catch (e, st) {
        _log.fine(
          'sample original playback failed, falling back to tts',
          e,
          st,
        );
        if (_disposed || gen != _gen) return;
        _setSampleState(loading: false, playing: false);
      }
    }

    final target = PronounceTarget.tryCreate(
      text: item.text,
      localeTag: learningLang,
      surfaceId: PronounceSurfaceId.flashcard,
    );
    if (target == null) return;
    final playback = _readPronounceState();
    if (playback.isPlayingFor(target) || playback.isLoadingFor(target)) {
      _activePronounceTarget = null;
      await _pronounce.stop();
      return;
    }
    await stopTakePreview();
    await stopSample();
    if (_disposed || !context.mounted) return;
    _activePronounceTarget = target;
    final l10n = AppLocalizations.of(context)!;
    try {
      await _pronounce.play(target);
    } on AuthFailure {
      if (_disposed || !context.mounted) return;
      AppNotice.info(context, l10n.pronounceSignInRequired);
    } on CreditsFailure catch (failure) {
      if (_disposed || !context.mounted) return;
      final router = GoRouter.maybeOf(context);
      AppNotice.warning(
        context,
        creditsFailureMessage(failure, l10n),
        action: router == null ? null : creditsCtaAction(router, l10n),
      );
    } on AppFailure {
      if (_disposed || !context.mounted) return;
      AppNotice.error(context, l10n.pronounceFailed);
    }
  }
}

/// Navigates from a Today's 5 minutes item to its underlying media or Craft source.
Future<void> openTodayFiveSource(
  BuildContext context,
  WidgetRef ref,
  TodayFiveItem item,
) async {
  if (item.isSample) {
    await launchStarterSample(context, ref);
    return;
  }
  if (item.mediaId case final mediaId?) {
    openPlayerLaunch(
      context,
      PlayerLaunchRequest(
        mediaId: mediaId,
        startSec: item.startSec,
        endSec: item.endSec,
        autoplay: true,
        activateClipWindow: item.startSec != null && item.endSec != null,
        restoreSession: false,
      ),
    );
    return;
  }
  if (item.craftEntryId != null) {
    await context.push('/craft');
  }
}

/// Builds a [TodayFiveOriginalAudioPlayer] wired to Riverpod providers.
TodayFiveOriginalAudioPlayer createTodayFiveOriginalAudioPlayer(
  WidgetRef ref, {
  required RecordingPreviewPlayback Function() readPreviewPlayer,
  required Future<Directory> Function() resolveCaptureDir,
  required void Function({required bool loading, required bool playing})
  onSampleStateChanged,
}) {
  return TodayFiveOriginalAudioPlayer(
    pronounce: ref.read(pronouncePlaybackControllerProvider.notifier),
    readPronounceState: () => ref.read(pronouncePlaybackControllerProvider),
    readPreviewPlayer: readPreviewPlayer,
    resolveCaptureDir: resolveCaptureDir,
    loadSampleManifest: () => ref.read(starterSampleManifestProvider.future),
    loadSampleBytes: (manifest) =>
        ref.read(starterSampleLoaderProvider).loadAudioBytes(manifest),
    onSampleStateChanged: onSampleStateChanged,
  );
}
