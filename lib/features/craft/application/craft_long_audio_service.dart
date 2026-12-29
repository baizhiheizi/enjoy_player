/// Async upload and polling service for 3–10 minute Craft voice takes.
library;

import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/utils/file_cleanup.dart';
import 'package:enjoy_player/data/api/api_exception.dart';
import 'package:enjoy_player/data/api/services/ai/asr_api.dart';
import 'package:enjoy_player/data/api/services/ai/asr_media_upload_api.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_long_form_models.dart';
import 'package:enjoy_player/features/craft/application/craft_capture_coordinator.dart';
import 'package:enjoy_player/features/craft/application/craft_failure_mapper.dart';
import 'package:enjoy_player/features/craft/application/craft_session_env.dart';
import 'package:enjoy_player/features/craft/domain/craft_draft.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';

const List<Duration> kCraftAsrPollLadder = [
  Duration(seconds: 2),
  Duration(seconds: 3),
  Duration(seconds: 5),
  Duration(seconds: 5),
  Duration(seconds: 8),
  Duration(seconds: 10),
];

const Duration kCraftAsrMaxPollWindow = Duration(minutes: 5);

const Set<int> _transientPollStatuses = {408, 425, 429, 500, 502, 503, 504};

const Set<String> _allowedAudioExtensions = {
  'wav',
  'm4a',
  'mp4',
  'mp3',
  'ogg',
  'webm',
  'flac',
  'aac',
};

const _uuid = Uuid();
final _log = logNamed('craft.longAudio');

typedef CraftLongAudioTranscribed =
    Future<bool> Function({
      required String text,
      required String? detectedLanguage,
      required int durationMs,
      required bool limitReached,
      required String ownerId,
    });

final class _LongAudioTranscript {
  const _LongAudioTranscript({
    required this.text,
    required this.detectedLanguage,
    required this.durationMs,
  });

  final String text;
  final String? detectedLanguage;
  final int durationMs;
}

final class _PendingLongAudioAttempt {
  _PendingLongAudioAttempt({
    required this.audioPath,
    required this.ownerId,
    required this.durationMs,
    required this.limitReached,
    required this.mediaReference,
    required this.idempotencyKey,
  });

  final String audioPath;
  final String ownerId;
  final int durationMs;
  final bool limitReached;
  String mediaReference;
  String idempotencyKey;
  bool mediaUploaded = false;
  String? jobId;
  _LongAudioTranscript? cachedTranscript;

  void resetRemoteKeys() {
    jobId = null;
    mediaUploaded = false;
    final keys = createCraftLongAudioKeys(audioPath);
    mediaReference = keys.mediaReference;
    idempotencyKey = keys.idempotencyKey;
  }
}

({String mediaReference, String idempotencyKey}) createCraftLongAudioKeys(
  String audioPath,
) {
  final rawExt = p
      .extension(audioPath)
      .toLowerCase()
      .replaceFirst('.', '')
      .replaceAll(RegExp(r'[^a-z0-9]'), '');
  final ext = _allowedAudioExtensions.contains(rawExt) ? rawExt : 'wav';
  return (
    mediaReference: '${_uuid.v4()}.$ext',
    idempotencyKey: 'craft-${_uuid.v4()}',
  );
}

String craftLongAudioContentTypeForPath(String audioPath) {
  final ext = p.extension(audioPath).toLowerCase().replaceFirst('.', '');
  return switch (ext) {
    'm4a' || 'mp4' => 'audio/mp4',
    'mp3' => 'audio/mpeg',
    'ogg' => 'audio/ogg',
    'webm' => 'audio/webm',
    'flac' => 'audio/flac',
    'aac' => 'audio/aac',
    _ => 'audio/wav',
  };
}

final class CraftLongAudioService {
  CraftLongAudioService({
    required this.env,
    required this._readAsrApi,
    required this._readUploadApi,
    Future<void> Function(Duration delay)? sleep,
    DateTime Function()? clock,
    Duration? maxPollWindow,
  }) : _sleep = sleep ?? Future<void>.delayed,
       _clock = clock ?? DateTime.now,
       _maxPollWindow = maxPollWindow ?? kCraftAsrMaxPollWindow;

  final CraftSessionEnv env;
  final AsrApi Function() _readAsrApi;
  final AsrMediaUploadApi Function() _readUploadApi;
  final Future<void> Function(Duration delay) _sleep;
  final DateTime Function() _clock;
  final Duration _maxPollWindow;

  int _generation = 0;
  _PendingLongAudioAttempt? _pending;

  bool get hasPending => _pending != null;

  Future<bool> run(
    CraftCapturedVoiceClip clip, {
    required CraftLongAudioTranscribed onTranscribed,
  }) async {
    final previous = _pending;
    if (previous != null && previous.audioPath != clip.path) {
      await deleteFileIfExists(previous.audioPath, log: _log);
    }
    final keys = createCraftLongAudioKeys(clip.path);
    final attempt = _PendingLongAudioAttempt(
      audioPath: clip.path,
      ownerId: clip.originatingUserId,
      durationMs: clip.durationMs,
      limitReached: clip.limitReached,
      mediaReference: keys.mediaReference,
      idempotencyKey: keys.idempotencyKey,
    );
    _pending = attempt;
    if (env.isMounted) {
      env.patchState((s) => s.copyWith(hasPendingLongAudio: true));
    }
    await _execute(attempt, onTranscribed: onTranscribed);
    return identical(_pending, attempt);
  }

  Future<void> retry({required CraftLongAudioTranscribed onTranscribed}) async {
    final attempt = _pending;
    if (attempt == null) return;
    await _execute(attempt, onTranscribed: onTranscribed);
  }

  Future<void> discard() async {
    ++_generation;
    final attempt = _pending;
    _pending = null;
    if (env.isMounted) {
      env.patchState(
        (s) => s.copyWith(
          clearLongAudioPhase: true,
          hasPendingLongAudio: false,
          clearFailure: true,
        ),
      );
    }
    await deleteFileIfExists(attempt?.audioPath, log: _log);
  }

  void handleAccountSwitch() {
    ++_generation;
    final attempt = _pending;
    _pending = null;
    unawaited(deleteFileIfExists(attempt?.audioPath, log: _log));
  }

  Future<void> dispose() async {
    ++_generation;
    final attempt = _pending;
    _pending = null;
    await deleteFileIfExists(attempt?.audioPath, log: _log);
  }

  Future<void> _execute(
    _PendingLongAudioAttempt attempt, {
    required CraftLongAudioTranscribed onTranscribed,
  }) async {
    final generation = ++_generation;
    final currentSession = env.guard(attempt.ownerId);
    bool isActive() =>
        currentSession() &&
        generation == _generation &&
        identical(_pending, attempt);

    env.patchState((s) => s.copyWith(clearFailure: true));
    try {
      var transcript = attempt.cachedTranscript;
      if (transcript == null) {
        transcript = await _uploadAndPoll(attempt, isActive: isActive);
        if (transcript == null || !isActive()) return;
        attempt.cachedTranscript = transcript;
      }

      env.patchState((s) => s.copyWith(clearLongAudioPhase: true));
      final handled = await onTranscribed(
        text: transcript.text,
        detectedLanguage: transcript.detectedLanguage,
        durationMs: transcript.durationMs,
        limitReached: attempt.limitReached,
        ownerId: attempt.ownerId,
      );
      if (!isActive()) return;
      if (handled) {
        _pending = null;
        env.patchState((s) => s.copyWith(hasPendingLongAudio: false));
        await deleteFileIfExists(attempt.audioPath, log: _log);
      }
    } on Object catch (e, st) {
      if (!isActive()) return;
      _log.warning('Long-audio Craft transcription failed: $e', e, st);
      env.patchState(
        (s) => s.copyWith(
          clearLongAudioPhase: true,
          hasPendingLongAudio: true,
          failure: _mapLongAudioFailure(e),
        ),
      );
    }
  }

  Future<_LongAudioTranscript?> _uploadAndPoll(
    _PendingLongAudioAttempt attempt, {
    required bool Function() isActive,
  }) async {
    final asrApi = _readAsrApi();
    final uploadApi = _readUploadApi();
    final clampedDuration = (attempt.durationMs / 1000)
        .round()
        .clamp(180, 600)
        .toDouble();

    var jobId = attempt.jobId?.trim() ?? '';
    if (jobId.isEmpty) {
      if (!attempt.mediaUploaded) {
        env.patchState(
          (s) => s.copyWith(longAudioPhase: CraftLongAudioPhase.uploading),
        );
        final uploaded = await uploadApi.upload(
          mediaReference: attempt.mediaReference,
          filePath: attempt.audioPath,
          contentType: craftLongAudioContentTypeForPath(attempt.audioPath),
        );
        if (!isActive()) return null;
        attempt.mediaReference = uploaded.mediaReference;
        attempt.mediaUploaded = true;
      }

      env.patchState(
        (s) => s.copyWith(longAudioPhase: CraftLongAudioPhase.transcribing),
      );
      final accepted = await asrApi.submitLongForm(
        mediaReference: attempt.mediaReference,
        durationSeconds: clampedDuration,
        idempotencyKey: attempt.idempotencyKey,
        source: 'craft',
      );
      if (!isActive()) return null;
      jobId = accepted.jobId.trim();
      if (jobId.isEmpty) {
        throw const ApiException(
          message: 'Missing transcription job ID',
          statusCode: 502,
        );
      }
      attempt.jobId = jobId;
    } else {
      env.patchState(
        (s) => s.copyWith(longAudioPhase: CraftLongAudioPhase.transcribing),
      );
    }

    final pollStartedAt = _clock();
    var pollAttempt = 0;

    while (true) {
      if (!isActive()) return null;
      final index = pollAttempt < kCraftAsrPollLadder.length
          ? pollAttempt
          : kCraftAsrPollLadder.length - 1;
      pollAttempt += 1;
      await _sleep(kCraftAsrPollLadder[index]);
      if (!isActive()) return null;

      final AsrLongFormJob job;
      try {
        job = await asrApi.getTranscriptionJob(jobId);
      } on Object catch (e) {
        if (!isActive()) return null;
        final elapsed = _clock().difference(pollStartedAt);
        if (!_isTransientPollError(e) || elapsed >= _maxPollWindow) rethrow;
        continue;
      }
      if (!isActive()) return null;

      if (job.status == AsrLongFormJobStatus.completed) {
        final transcript = job.transcript;
        final text = transcript?.text.trim() ?? '';
        if (text.isEmpty) {
          attempt.resetRemoteKeys();
          throw const ApiException(
            message: 'Empty transcription result',
            statusCode: 502,
          );
        }
        final durationSec =
            transcript?.actualDurationSeconds ??
            job.usage?.actualDurationSeconds ??
            clampedDuration;
        final resolvedMs = durationSec > 0
            ? (durationSec * 1000).round()
            : attempt.durationMs;
        return _LongAudioTranscript(
          text: text,
          detectedLanguage: transcript?.language,
          durationMs: resolvedMs,
        );
      }

      if (job.status == AsrLongFormJobStatus.failed) {
        attempt.resetRemoteKeys();
        throw ApiException(
          message: job.failure?.message ?? 'Transcription failed',
          statusCode: 502,
          body: job.failure?.category,
        );
      }

      if (_clock().difference(pollStartedAt) >= _maxPollWindow) {
        throw TimeoutException('Transcription timed out', _maxPollWindow);
      }
    }
  }

  bool _isTransientPollError(Object error) {
    if (error is SocketException || error is TimeoutException) return true;
    if (error is ApiException) {
      return _transientPollStatuses.contains(error.statusCode);
    }
    return false;
  }

  CraftFailure _mapLongAudioFailure(Object error) {
    if (error is CreditsFailure) return CraftCreditsFailure(error);
    if (error is ApiException && error.statusCode == 402) {
      return CraftCreditsFailure(CreditsFailure.fromApiException(error));
    }
    if (error is ApiException && error.statusCode == 401) {
      return const CraftSignInRequiredFailure();
    }
    if (error is SocketException) return const CraftOfflineFailure();
    final mapped = mapCraftFailure(error, isVoice: true);
    if (mapped is CraftProRequiredFailure) return mapped;
    return const CraftLongAudioUploadFailure();
  }
}
