/// Rotating on-disk log file under application support.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:enjoy_player/core/logging/log_redaction.dart';
import 'package:logging/logging.dart';
import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

const int kLogFileMaxBytes = 2 * 1024 * 1024;
const int kLogFileRetentionCount = 3;
const String kLogFileBaseName = 'enjoy-player.log';

final class _PendingLogWrite {
  _PendingLogWrite(this.bytes, this.flush, this.done);

  final Uint8List bytes;
  final bool flush;
  final Completer<void> done;
}

/// Active rotating log sink (null until [LogFileSink.ensureInitialized]).
class LogFileSink {
  LogFileSink._(this._directory);

  final Directory _directory;
  File? _activeFile;
  int _activeSize = 0;
  bool _dirtySinceFlush = false;

  final List<_PendingLogWrite> _pending = <_PendingLogWrite>[];
  Future<void>? _draining;

  @visibleForTesting
  int debugDiskWriteCount = 0;

  @visibleForTesting
  int debugFlushCount = 0;

  static LogFileSink? _instance;

  static LogFileSink? get instance => _instance;

  /// Resets the singleton so the next [ensureInitialized] call creates a fresh
  /// instance. Tests **must** call this in [tearDown] after any test that
  /// exercises [LogFileSink] or [setupAppLogging].
  @visibleForTesting
  static void debugResetInstance() {
    _instance = null;
  }

  static Future<LogFileSink?> ensureInitialized() async {
    if (_instance != null) return _instance;
    try {
      final support = await getApplicationSupportDirectory();
      final dir = Directory(p.join(support.path, 'logs'));
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      _instance = LogFileSink._(dir);
      await _instance!._openActiveFile();
      return _instance;
    } on Object {
      return null;
    }
  }

  Directory get directory => _directory;

  Iterable<File> listLogFiles() sync* {
    yield File(p.join(_directory.path, kLogFileBaseName));
    for (var i = 1; i < kLogFileRetentionCount; i++) {
      yield File(p.join(_directory.path, '$kLogFileBaseName.$i'));
    }
  }

  Future<void> _openActiveFile() async {
    _activeFile = File(p.join(_directory.path, kLogFileBaseName));
    if (await _activeFile!.exists()) {
      _activeSize = await _activeFile!.length();
    } else {
      _activeSize = 0;
    }
  }

  static void _appendFormattedRecord(StringBuffer buffer, LogRecord record) {
    buffer
      ..write('[${record.time.toUtc().toIso8601String()}] ')
      ..write('[${record.level.name}] ${record.loggerName}: ${record.message}');
    if (record.error != null) {
      buffer.write('\n  error: ${record.error}');
    }
    if (record.stackTrace != null) {
      buffer.write('\n  stack:\n${record.stackTrace}');
    }
    buffer.write('\n');
  }

  Future<void> writeRecord(LogRecord record) {
    final buffer = StringBuffer();
    _appendFormattedRecord(buffer, record);
    return _enqueueWrite(
      redactLogLine(buffer.toString()),
      flush: record.level >= Level.SEVERE,
    );
  }

  /// Appends every record in one queued write.
  ///
  /// The pre-banner flush hands over a full buffer at once; appending it line
  /// by line costs one open + close per record, which is the whole burst's I/O
  /// multiplied by its record count.
  Future<void> writeRecords(Iterable<LogRecord> records) {
    final buffer = StringBuffer();
    var hasSevere = false;
    for (final record in records) {
      _appendFormattedRecord(buffer, record);
      if (record.level >= Level.SEVERE) hasSevere = true;
    }
    final joined = buffer.toString();
    if (joined.isEmpty) return Future<void>.value();
    return _enqueueWrite(redactLogLine(joined), flush: hasSevere);
  }

  Future<void> writeRawLine(String line) {
    return _enqueueWrite(redactLogLine('$line\n'));
  }

  Future<void> flush() async {
    await _draining;
    if (!_dirtySinceFlush) return;
    final active = _activeFile;
    if (active == null || !await active.exists()) {
      _dirtySinceFlush = false;
      return;
    }
    final raf = await active.open(mode: FileMode.append);
    try {
      await raf.flush();
      debugFlushCount++;
      _dirtySinceFlush = false;
    } finally {
      await raf.close();
    }
  }

  Future<void> close() => flush();

  Future<void> _enqueueWrite(String text, {bool flush = false}) {
    final bytes = Uint8List.fromList(utf8.encode(text));
    final completer = Completer<void>();
    _pending.add(_PendingLogWrite(bytes, flush, completer));
    _draining ??= _drainPending().whenComplete(() {
      _draining = null;
    });
    return completer.future;
  }

  Future<void> _drainPending() async {
    await Future<void>.value();
    while (_pending.isNotEmpty) {
      final items = List<_PendingLogWrite>.of(_pending);
      _pending.clear();
      try {
        await _writeCoalescedBatch(items);
        for (final item in items) {
          item.done.complete();
        }
      } on Object catch (error, stackTrace) {
        for (final item in items) {
          item.done.completeError(error, stackTrace);
        }
      }
    }
  }

  Future<void> _writeCoalescedBatch(List<_PendingLogWrite> items) async {
    final file = _activeFile;
    if (file == null) return;
    final builder = BytesBuilder(copy: false);
    var forceFlush = false;

    for (final item in items) {
      final itemLen = item.bytes.length;
      if (_activeSize + builder.length + itemLen > kLogFileMaxBytes) {
        if (builder.isNotEmpty) {
          await _writeChunk(builder.takeBytes(), flush: forceFlush);
          forceFlush = false;
        }
        await _rotate();
      }
      builder.add(item.bytes);
      if (item.flush) forceFlush = true;
    }

    if (builder.isNotEmpty) {
      await _writeChunk(builder.takeBytes(), flush: forceFlush);
    }
  }

  Future<void> _writeChunk(Uint8List bytes, {required bool flush}) async {
    final active = _activeFile;
    if (active == null) return;
    await active.writeAsBytes(bytes, mode: FileMode.append, flush: flush);
    _activeSize += bytes.length;
    debugDiskWriteCount++;
    if (flush) {
      debugFlushCount++;
      _dirtySinceFlush = false;
    } else {
      _dirtySinceFlush = true;
    }
  }

  Future<void> _rotate() async {
    final oldest = File(
      p.join(
        _directory.path,
        '$kLogFileBaseName.${kLogFileRetentionCount - 1}',
      ),
    );
    if (await oldest.exists()) {
      await oldest.delete();
    }
    for (var i = kLogFileRetentionCount - 2; i >= 1; i--) {
      final src = File(p.join(_directory.path, '$kLogFileBaseName.$i'));
      if (!await src.exists()) continue;
      await src.rename(p.join(_directory.path, '$kLogFileBaseName.${i + 1}'));
    }
    final current = File(p.join(_directory.path, kLogFileBaseName));
    if (await current.exists()) {
      await current.rename(p.join(_directory.path, '$kLogFileBaseName.1'));
    }
    _activeSize = 0;
    _dirtySinceFlush = false;
    _activeFile = File(p.join(_directory.path, kLogFileBaseName));
  }
}
