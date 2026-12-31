/// Debounced per-line write buffer for auto-translated transcript rows.
library;

import 'dart:async';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/transcript/domain/auto_translate.dart';
import 'package:logging/logging.dart';

typedef PendingAutoTranslateLine = ({String text, String? sourceKey});

typedef AutoTranslateApplyFn = Future<void> Function(
  String aiTranscriptId,
  Map<int, PendingAutoTranslateLine> updates,
);

/// Coalesces per-line auto-translate writes into debounced row upserts.
class AutoTranslateWriteBuffer {
  AutoTranslateWriteBuffer({
    required this._applyLines,
    this._flushInterval = kAutoTranslateFlushInterval,
    Logger? log,
  }) : _log = log ?? logNamed('AutoTranslateWriteBuffer');

  final AutoTranslateApplyFn _applyLines;
  final Duration _flushInterval;
  final Logger _log;

  Map<String, Map<int, PendingAutoTranslateLine>> _pending = {};
  Timer? _flushTimer;
  Future<void>? _flushChain;
  bool _disposed = false;

  bool get hasPending => _pending.isNotEmpty;

  bool get isDisposed => _disposed;

  /// Applies [update] onto [line], clearing `sourceKey` when text is blank.
  static TranscriptLine applyLineUpdate(
    TranscriptLine line,
    PendingAutoTranslateLine update,
  ) => TranscriptLine(
    text: update.text,
    startMs: line.startMs,
    durationMs: line.durationMs,
    sourceKey: update.text.trim().isEmpty ? null : update.sourceKey,
  );

  void add({
    required String aiTranscriptId,
    required int lineIndex,
    required String text,
    String? sourceKey,
  }) {
    if (_disposed || lineIndex < 0) return;
    _pending.putIfAbsent(aiTranscriptId, () => {})[lineIndex] = (
      text: text,
      sourceKey: sourceKey,
    );
    _scheduleFlush();
  }

  void clearTrack(String aiTranscriptId) {
    _pending.remove(aiTranscriptId);
  }

  List<TranscriptLine> overlayPending(String rowId, List<TranscriptLine> base) {
    final pending = _pending[rowId];
    if (pending == null || pending.isEmpty) return base;
    return [
      for (var i = 0; i < base.length; i++)
        pending.containsKey(i)
            ? applyLineUpdate(base[i], pending[i]!)
            : base[i],
    ];
  }

  void _scheduleFlush() {
    if (_disposed) return;
    _flushTimer ??= Timer(_flushInterval, () {
      _flushTimer = null;
      if (_disposed) return;
      unawaited(
        flush().catchError((Object e, StackTrace st) {
          _log.warning('auto-translate flush failed', e, st);
        }),
      );
    });
  }

  Future<void> flush() {
    final previous = _flushChain ?? Future<void>.value();
    final run = previous.then((_) => _drain());
    _flushChain = run.then<void>((_) {}, onError: (Object e, StackTrace st) {});
    return run;
  }

  Future<void> _drain() async {
    _flushTimer?.cancel();
    _flushTimer = null;
    while (_pending.isNotEmpty) {
      final batch = _pending;
      _pending = {};
      for (final entry in batch.entries) {
        await _applyLines(entry.key, entry.value);
      }
    }
  }

  /// Cancels any scheduled flush timer and attempts a guarded final flush.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _flushTimer?.cancel();
    _flushTimer = null;
    if (_pending.isEmpty) return;
    unawaited(
      flush().catchError((Object e, StackTrace st) {
        _log.fine('auto-translate dispose flush skipped', e, st);
      }),
    );
  }
}
