/// Attaches [Logger.root] output to Flutter DevTools / debug console.
///
/// Mirrors [Level.INFO] and higher (and any record carrying [LogRecord.error] /
/// [LogRecord.stackTrace]) to [debugPrint] so `flutter run` and plain terminals
/// show the same lines as DevTools. In debug mode, [Level.FINE] and below are
/// also mirrored to [debugPrint].
///
/// All builds also persist redacted records to a rotating file when supported.
/// The session banner ([writeDiagnosticSessionHeader]) is enqueued before any
/// other record: records that arrive while it is still being composed are
/// buffered and flushed after it, so the banner stays the first line of the
/// session in the log file even though startup no longer awaits it. The buffer
/// holds at most [kPreSessionBannerRecordCapacity] records (oldest dropped,
/// one warning per session) so a slow sink init cannot grow it without bound.
library;

import 'dart:async';
import 'dart:developer' as developer;

import 'package:enjoy_player/core/logging/diagnostic_log_config.dart';
import 'package:enjoy_player/core/logging/diagnostic_session_header.dart';
import 'package:enjoy_player/core/logging/log_file_sink.dart';
import 'package:enjoy_player/core/logging/log_redaction.dart';
import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

typedef DeveloperLogCallback = void Function(
  String message, {
  String name,
  int level,
  Object? error,
  StackTrace? stackTrace,
});

void _defaultDeveloperLog(
  String message, {
  String name = '',
  int level = 0,
  Object? error,
  StackTrace? stackTrace,
}) {
  developer.log(
    message,
    name: name,
    level: level,
    error: error,
    stackTrace: stackTrace,
  );
}

LogRecord _redactRecord(LogRecord record) {
  final message = redactLogLine(record.message);
  final error = record.error == null
      ? null
      : redactLogLine(record.error.toString());
  final stackTrace = record.stackTrace == null
      ? null
      : StackTrace.fromString(redactLogLine(record.stackTrace.toString()));
  return LogRecord(
    record.level,
    message,
    record.loggerName,
    error,
    stackTrace,
    record.zone,
  );
}

/// Maximum records held while the session banner is composing; older records
/// are dropped beyond this so a hanging sink init cannot grow the buffer
/// without bound.
const int kPreSessionBannerRecordCapacity = 256;

bool _loggingHooked = false;
StreamSubscription<LogRecord>? _logSubscription;
Future<void>? _sessionBannerFuture;
bool _sessionBannerReady = false;
final List<LogRecord> _recordsBeforeSessionBanner = <LogRecord>[];
bool _preBannerBufferOverflowWarned = false;

/// Resets the [Logger.root] listener so a subsequent [setupAppLogging] call
/// re-attaches logging. Safe to call even when logging was never initialized.
///
/// All resettable state — including the generation bump, which precedes the
/// buffer clear — is mutated in one synchronous prefix before the first
/// await, so no listener callback or in-flight banner continuation can
/// interleave; a banner that resumes afterwards fails its generation check
/// instead of flushing stale records or flipping readiness.
///
/// Tests **must** call this between test runs (typically in [tearDown]) because
/// [Logger.root], [LogFileSink._instance], and the session-banner state are
/// process-global.
@visibleForTesting
Future<void> debugResetAppLogging() async {
  _sessionBannerGeneration++;
  _recordsBeforeSessionBanner.clear();
  _sessionBannerReady = false;
  _sessionBannerFuture = null;
  _loggingHooked = false;
  _preBannerBufferOverflowWarned = false;
  DiagnosticLogConfig.verboseEnabled = false;
  final subscription = _logSubscription;
  _logSubscription = null;
  await subscription?.cancel();
}

/// The in-flight session banner write, or null when none is pending.
@visibleForTesting
Future<void>? get debugSessionBannerFuture => _sessionBannerFuture;

/// Call once after [WidgetsFlutterBinding.ensureInitialized].
///
/// Never blocks the caller on the banner: it returns once the sink is ready
/// and the root listener is attached; the banner write continues in the
/// background and buffers early records until it lands.
Future<void> setupAppLogging({
  @visibleForTesting DebugPrintCallback? debugPrintSink,
  @visibleForTesting DeveloperLogCallback? developerLogSink,
}) async {
  if (_loggingHooked) return;
  _loggingHooked = true;

  final emitDebugPrint = debugPrintSink ?? debugPrint;
  final emitDeveloperLog = developerLogSink ?? _defaultDeveloperLog;

  Logger.root.level = kDebugMode ? Level.ALL : Level.INFO;
  _logSubscription = Logger.root.onRecord.listen((record) {
    final redacted = _redactRecord(record);
    final mirrorToStdout =
        redacted.level >= Level.INFO ||
        redacted.error != null ||
        redacted.stackTrace != null;

    if (DiagnosticLogConfig.shouldPersistRecord(redacted)) {
      _persistRecord(redacted);
    }

    if (mirrorToStdout || kDebugMode) {
      final header = '[${redacted.level.name}] ${redacted.loggerName}:';
      emitDebugPrint('$header ${redacted.message}');
      if (redacted.error != null) {
        emitDebugPrint('$header error: ${redacted.error}');
      }
      if (redacted.stackTrace != null) {
        emitDebugPrint('$header stack:\n${redacted.stackTrace}');
      }
    }
    emitDeveloperLog(
      redacted.message,
      name: redacted.loggerName,
      level: redacted.level.value,
      error: redacted.error,
      stackTrace: redacted.stackTrace,
    );
  });

  unawaited(DiagnosticLogConfig.loadFromDeviceGlobalSettings());
  _scheduleSessionBanner();
}

int _sessionBannerGeneration = 0;

void _scheduleSessionBanner() {
  final generation = ++_sessionBannerGeneration;
  _sessionBannerFuture = _writeSessionBanner(generation);
}

Future<void> _writeSessionBanner(int generation) async {
  try {
    await writeDiagnosticSessionHeader();
  } on Object catch (e, st) {
    Logger('logging').warning('session header write failed', e, st);
  }
  if (generation != _sessionBannerGeneration) return;
  try {
    await _flushRecordsBeforeSessionBanner();
  } on Object catch (e, st) {
    Logger('logging').warning('session record flush failed', e, st);
  }
  if (generation != _sessionBannerGeneration) return;
  _sessionBannerReady = true;
  _drainRecordsBufferedDuringFlush();
}

void _persistRecord(LogRecord record) {
  if (_sessionBannerReady) {
    unawaited(LogFileSink.instance?.writeRecord(record));
    return;
  }
  _bufferRecordBeforeSessionBanner(record);
}

void _bufferRecordBeforeSessionBanner(LogRecord record) {
  _recordsBeforeSessionBanner.add(record);
  if (_recordsBeforeSessionBanner.length <= kPreSessionBannerRecordCapacity) {
    return;
  }
  _recordsBeforeSessionBanner.removeAt(0);
  if (_preBannerBufferOverflowWarned) return;
  _preBannerBufferOverflowWarned = true;
  scheduleMicrotask(() {
    Logger('logging').warning(
      'pre-banner record buffer capped at $kPreSessionBannerRecordCapacity; '
      'oldest records dropped',
    );
  });
}

Future<void> _flushRecordsBeforeSessionBanner() async {
  final sink = LogFileSink.instance;
  if (sink == null) {
    _recordsBeforeSessionBanner.clear();
    return;
  }
  final batch = List<LogRecord>.of(_recordsBeforeSessionBanner);
  _recordsBeforeSessionBanner.clear();
  if (batch.isEmpty) return;
  await sink.writeRecords(batch);
}

void _drainRecordsBufferedDuringFlush() {
  final sink = LogFileSink.instance;
  if (sink == null) {
    _recordsBeforeSessionBanner.clear();
    return;
  }
  final residual = List<LogRecord>.of(_recordsBeforeSessionBanner);
  _recordsBeforeSessionBanner.clear();
  for (final record in residual) {
    unawaited(sink.writeRecord(record));
  }
}
