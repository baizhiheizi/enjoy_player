import 'dart:async';
import 'dart:isolate';

import 'package:logging/logging.dart';
import 'package:meta/meta.dart';

import '../failures.dart';
import '../request.dart';
import 'espeak_ng_synthesizer.dart';
import 'native_paths.dart';
import 'spoken_reference.dart';

final _log = Logger('forced_alignment');

final class _EspeakBatchJob {
  const _EspeakBatchJob({
    required this.id,
    required this.reply,
    required this.texts,
    required this.language,
    this.libraryPath,
    this.dataPath,
    this.phonemesOnly = false,
    this.progressPort,
  });

  final int id;
  final SendPort reply;
  final List<String> texts;
  final String language;
  final String? libraryPath;
  final String? dataPath;
  final bool phonemesOnly;
  final SendPort? progressPort;
}

final class _EspeakCancel {
  const _EspeakCancel(this.id);

  final int id;
}

final class _EspeakBatchResult {
  const _EspeakBatchResult(this.results, this.synthesizedCount);

  final List<Object> results;
  final int synthesizedCount;
}

/// One long-lived isolate owns every eSpeak-NG call.
///
/// eSpeak-NG process-global APIs are not safe across overlapping
/// `Isolate.spawn` workers. All production synth goes through this host;
/// DTW isolates receive a finished [ReferenceAudio] only.
@pragma('vm:entry-point')
void _espeakSynthIsolateMain(SendPort ready) {
  final inbox = ReceivePort();
  var cancelled = false;
  int? currentId;

  Future<void> runBatchJob(_EspeakBatchJob message) async {
    currentId = message.id;
    cancelled = false;
    setEspeakNativePathOverrides(
      libraryPath: message.libraryPath,
      dataPath: message.dataPath,
    );
    final results = <Object>[];
    var synthesizedCount = 0;
    final synthesizer = EspeakNgSynthesizer(
      isCancelled: () => cancelled,
      phonemesOnly: message.phonemesOnly,
    );
    try {
      for (var i = 0; i < message.texts.length; i++) {
        if (i > 0) await Future<void>.delayed(Duration.zero);
        if (cancelled) {
          results.add(
            const SpokenReferenceException(
              reason: AlignmentFailureReason.cancelled,
              message: 'spoken reference cancelled',
            ),
          );
          break;
        }
        try {
          results.add(
            synthesizer.synthesize(
              text: message.texts[i],
              language: message.language,
            ),
          );
          synthesizedCount++;
          message.progressPort?.send(synthesizedCount);
        } on SpokenReferenceException catch (e) {
          results.add(e);
          if (e.reason == AlignmentFailureReason.cancelled ||
              e.reason == AlignmentFailureReason.unsupportedLanguage) {
            break;
          }
        } catch (e, st) {
          _log.warning('eSpeak synth isolate failed', e, st);
          results.add(SpokenReferenceException(message: e.toString()));
        }
      }
      message.reply.send(_EspeakBatchResult(results, synthesizedCount));
    } finally {
      currentId = null;
      cancelled = false;
    }
  }

  inbox.listen((message) {
    if (message is _EspeakCancel) {
      if (currentId == message.id) cancelled = true;
      return;
    }
    if (message is! _EspeakBatchJob) return;
    unawaited(runBatchJob(message));
  });
  ready.send(inbox.sendPort);
}

/// Serial production synthesizer. Safe to call from many `align` jobs.
final class EspeakSynthHost {
  static SendPort? _commands;
  static Future<void>? _starting;
  static Future<void> _queue = Future<void>.value();
  static int _nextId = 1;
  static int _debugReceivePortCount = 0;
  static int _debugLastBatchSynthesizedCount = 0;

  @visibleForTesting
  static int get debugReceivePortCount => _debugReceivePortCount;

  @visibleForTesting
  static int get debugLastBatchSynthesizedCount =>
      _debugLastBatchSynthesizedCount;

  @visibleForTesting
  static void Function(int synthesizedCount)? debugOnBatchItemSynthesized;

  @visibleForTesting
  static void debugResetReceivePortCount() {
    _debugReceivePortCount = 0;
  }

  @visibleForTesting
  static void debugResetBatchHooks() {
    _debugLastBatchSynthesizedCount = 0;
    debugOnBatchItemSynthesized = null;
  }

  static Future<void> _ensureStarted() async {
    if (_commands != null) return;
    _starting ??= () async {
      final ready = ReceivePort();
      try {
        await Isolate.spawn(
          _espeakSynthIsolateMain,
          ready.sendPort,
          debugName: 'espeak_synth',
        );
        _commands = await ready.first as SendPort;
      } finally {
        ready.close();
      }
    }();
    try {
      await _starting;
    } catch (_) {
      _starting = null;
      rethrow;
    }
  }

  /// Speak [text] on the dedicated eSpeak isolate (one job at a time).
  ///
  /// [phonemesOnly] skips copying PCM onto the Dart heap (YouTube IPA).
  static Future<ReferenceAudio> synthesize({
    required String text,
    required String language,
    AlignmentCancelToken? cancel,
    bool phonemesOnly = false,
  }) async {
    final results = await synthesizeBatch(
      texts: [text],
      language: language,
      cancel: cancel,
      phonemesOnly: phonemesOnly,
    );
    final raw = results.single;
    if (raw is SpokenReferenceException) throw raw;
    if (raw is ReferenceAudio) return raw;
    throw SpokenReferenceException(
      message: 'unexpected synth payload ${raw.runtimeType}',
    );
  }

  /// Speak [texts] sequentially on the dedicated eSpeak isolate in one round-trip.
  ///
  /// Each entry in the returned list is a [ReferenceAudio] or a
  /// [SpokenReferenceException]. Supports cooperative cancellation between items.
  static Future<List<Object>> synthesizeBatch({
    required List<String> texts,
    required String language,
    AlignmentCancelToken? cancel,
    bool phonemesOnly = false,
  }) {
    if (cancel?.isCancelled ?? false) {
      return Future<List<Object>>.error(
        const SpokenReferenceException(
          reason: AlignmentFailureReason.cancelled,
          message: 'spoken reference cancelled',
        ),
      );
    }
    if (texts.isEmpty) {
      return Future<List<Object>>.value(const <Object>[]);
    }
    final previous = _queue;
    final released = Completer<void>();
    _queue = released.future;
    return () async {
      await previous;
      try {
        return await _synthesizeBatchUnlocked(
          texts: texts,
          language: language,
          cancel: cancel,
          phonemesOnly: phonemesOnly,
        );
      } finally {
        released.complete();
      }
    }();
  }

  static Future<List<Object>> _synthesizeBatchUnlocked({
    required List<String> texts,
    required String language,
    AlignmentCancelToken? cancel,
    bool phonemesOnly = false,
  }) async {
    await _ensureStarted();
    if (cancel?.isCancelled ?? false) {
      throw const SpokenReferenceException(
        reason: AlignmentFailureReason.cancelled,
        message: 'spoken reference cancelled',
      );
    }
    final id = _nextId++;
    _debugReceivePortCount++;
    final reply = ReceivePort();
    final onItem = debugOnBatchItemSynthesized;
    final progress = onItem == null ? null : ReceivePort();
    final progressSub = progress?.listen((count) {
      if (count is int) onItem?.call(count);
    });
    _commands!.send(
      _EspeakBatchJob(
        id: id,
        reply: reply.sendPort,
        texts: texts,
        language: language,
        libraryPath: resolveEspeakLibraryPath(),
        dataPath: resolveEspeakDataPath(),
        phonemesOnly: phonemesOnly,
        progressPort: progress?.sendPort,
      ),
    );
    cancel?.onCancel(() {
      _commands?.send(_EspeakCancel(id));
    });
    try {
      final raw = await reply.first;
      if (raw is _EspeakBatchResult) {
        _debugLastBatchSynthesizedCount = raw.synthesizedCount;
        if (cancel?.isCancelled ?? false) {
          throw const SpokenReferenceException(
            reason: AlignmentFailureReason.cancelled,
            message: 'spoken reference cancelled',
          );
        }
        return raw.results;
      }
      if (cancel?.isCancelled ?? false) {
        throw const SpokenReferenceException(
          reason: AlignmentFailureReason.cancelled,
          message: 'spoken reference cancelled',
        );
      }
      if (raw is List<Object>) return raw;
      throw SpokenReferenceException(
        message: 'unexpected synth payload ${raw.runtimeType}',
      );
    } finally {
      await progressSub?.cancel();
      progress?.close();
      reply.close();
    }
  }
}
