/// Live Omarchy theme and Hyprland corner-rounding watcher for Linux.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import 'package:enjoy_player/core/logging/log.dart';

import 'omarchy_palette.dart';

final _log = logNamed('omarchy.theme');

/// Streams the live [OmarchyPalette] from Omarchy state and Hyprland events.
///
/// Emits `null` when no valid Omarchy `colors.toml` is present. Uses
/// filesystem watches and Hyprland's `.socket2.sock` rather than timers.
class OmarchyThemeWatcher {
  OmarchyThemeWatcher({
    this.currentDirOverride,
    String? hyprlandEventSocketPathOverride,
    this.queryRoundingOverride,
    this.isLinuxOverride,
  }) : _socketPathOverride = hyprlandEventSocketPathOverride;

  final Directory? currentDirOverride;
  final String? _socketPathOverride;
  final Future<int?> Function()? queryRoundingOverride;
  final bool? isLinuxOverride;

  final StreamController<OmarchyPalette?> _controller =
      StreamController<OmarchyPalette?>.broadcast();
  final List<StreamSubscription<FileSystemEvent>> _fsSubs =
      <StreamSubscription<FileSystemEvent>>[];

  Timer? _debounceTimer;
  Timer? _reconnectTimer;
  Socket? _eventSocket;
  StreamSubscription<String>? _socketSub;
  bool _started = false;
  bool _disposed = false;
  bool _roundingInFlight = false;
  bool _roundingQueued = false;
  int _reconnectAttempt = 0;

  int _rounding = 0;
  bool _hasEmitted = false;
  OmarchyPalette? _lastEmitted;

  Stream<OmarchyPalette?> get stream {
    if (!_started && !_disposed) {
      unawaited(start());
    }
    return _controller.stream;
  }

  bool get _isLinux => isLinuxOverride ?? Platform.isLinux;

  Directory get _currentDir {
    if (currentDirOverride != null) return currentDirOverride!;
    final home = Platform.environment['HOME'] ?? '/';
    final stateHome =
        Platform.environment['XDG_STATE_HOME'] ??
        p.join(home, '.local', 'state');
    return Directory(p.join(stateHome, 'omarchy', 'current'));
  }

  String? get _eventSocketPath {
    if (_socketPathOverride != null) {
      return _socketPathOverride.isEmpty ? null : _socketPathOverride;
    }
    final sig = Platform.environment['HYPRLAND_INSTANCE_SIGNATURE'];
    final runtimeDir = Platform.environment['XDG_RUNTIME_DIR'];
    if (sig == null ||
        sig.isEmpty ||
        runtimeDir == null ||
        runtimeDir.isEmpty) {
      return null;
    }
    return p.join(runtimeDir, 'hypr', sig, '.socket2.sock');
  }

  /// Starts initial loading, filesystem watches, and Hyprland event listening.
  Future<void> start() async {
    if (_started || _disposed) return;
    _started = true;
    if (!_isLinux) {
      _emitIfChanged(null);
      return;
    }

    _rounding = await _fetchRounding() ?? 0;
    if (_disposed) return;
    await _reloadPalette();
    if (_disposed) return;
    _armFileWatches();
    unawaited(_connectEventSocket());
  }

  Future<void> _reloadPalette() async {
    if (_disposed) return;
    final themeDir = Directory(p.join(_currentDir.path, 'theme'));
    final colorsFile = File(p.join(themeDir.path, 'colors.toml'));
    if (!await colorsFile.exists()) {
      _emitIfChanged(null);
      return;
    }
    try {
      final contents = await colorsFile.readAsString();
      final lightMarker = await File(
        p.join(themeDir.path, 'light.mode'),
      ).exists();
      if (_disposed) return;
      final parsed = parseOmarchyColorsToml(
        contents,
        hasLightModeMarker: lightMarker,
        rounding: _rounding,
      );
      _emitIfChanged(parsed);
    } on Object catch (e, st) {
      _log.warning('failed to read Omarchy theme palette', e, st);
    }
  }

  void _emitIfChanged(OmarchyPalette? next) {
    if (_disposed || _controller.isClosed) return;
    if (_hasEmitted && _lastEmitted == next) return;
    _hasEmitted = true;
    _lastEmitted = next;
    _controller.add(next);
  }

  void _scheduleReload() {
    if (_disposed) return;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 80), () {
      if (_disposed) return;
      _armFileWatches();
      unawaited(_reloadPalette());
    });
  }

  void _armFileWatches() {
    for (final sub in _fsSubs) {
      unawaited(sub.cancel());
    }
    _fsSubs.clear();

    final targets = <String>{};
    final current = _currentDir;
    final ancestor = _nearestExistingAncestor(current);
    if (ancestor != null) {
      targets.add(ancestor.path);
    }
    if (current.existsSync()) {
      targets.add(current.path);
    }
    final themeDir = Directory(p.join(current.path, 'theme'));
    if (themeDir.existsSync()) {
      try {
        targets.add(themeDir.resolveSymbolicLinksSync());
      } on FileSystemException {
        targets.add(themeDir.path);
      }
    }

    for (final dirPath in targets) {
      try {
        final sub = Directory(dirPath)
            .watch(recursive: false)
            .listen(
              (_) => _scheduleReload(),
              onError: (Object error, StackTrace st) {
                _log.fine('theme watcher error on $dirPath: $error');
              },
            );
        _fsSubs.add(sub);
      } on FileSystemException catch (e) {
        _log.fine('unable to watch $dirPath: $e');
      }
    }
  }

  Directory? _nearestExistingAncestor(Directory target) {
    var cursor = target;
    while (!cursor.existsSync()) {
      final parent = cursor.parent;
      if (parent.path == cursor.path) return null;
      cursor = parent;
    }
    return cursor;
  }

  Future<void> _connectEventSocket() async {
    if (_disposed) return;
    final socketPath = _eventSocketPath;
    if (socketPath == null) return;
    final socketFile = File(socketPath);
    if (!socketFile.existsSync()) {
      _scheduleReconnect();
      return;
    }

    try {
      final socket = await Socket.connect(
        InternetAddress(socketPath, type: InternetAddressType.unix),
        0,
        timeout: const Duration(seconds: 2),
      );
      if (_disposed) {
        await socket.close();
        return;
      }
      _eventSocket = socket;
      _reconnectAttempt = 0;
      _socketSub = utf8.decoder
          .bind(socket)
          .transform(const LineSplitter())
          .listen(
            _onHyprlandEventLine,
            onError: (Object error, StackTrace st) {
              _handleSocketClosed();
            },
            onDone: _handleSocketClosed,
            cancelOnError: true,
          );
    } on Object catch (e) {
      _log.fine('Hyprland event socket connect failed: $e');
      _handleSocketClosed();
    }
  }

  void _onHyprlandEventLine(String line) {
    if (_disposed) return;
    if (line.startsWith('configreloaded>>')) {
      unawaited(_refreshRounding());
    }
  }

  void _handleSocketClosed() {
    _socketSub = null;
    _eventSocket?.destroy();
    _eventSocket = null;
    if (!_disposed) {
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    if (_disposed) return;
    _reconnectTimer?.cancel();
    const backoffsSeconds = <int>[1, 2, 5];
    final idx = _reconnectAttempt < backoffsSeconds.length
        ? _reconnectAttempt
        : backoffsSeconds.length - 1;
    final delay = Duration(seconds: backoffsSeconds[idx]);
    _reconnectAttempt++;
    _reconnectTimer = Timer(delay, () {
      if (!_disposed) {
        unawaited(_connectEventSocket());
      }
    });
  }

  Future<void> _refreshRounding() async {
    if (_disposed) return;
    if (_roundingInFlight) {
      _roundingQueued = true;
      return;
    }
    _roundingInFlight = true;
    try {
      do {
        _roundingQueued = false;
        final next = await _fetchRounding();
        if (_disposed) return;
        if (next != null && next != _rounding) {
          _rounding = next;
          if (_lastEmitted != null) {
            _emitIfChanged(_lastEmitted!.copyWith(rounding: _rounding));
          } else {
            await _reloadPalette();
          }
        }
      } while (_roundingQueued && !_disposed);
    } finally {
      _roundingInFlight = false;
    }
  }

  Future<int?> _fetchRounding() async {
    final override = queryRoundingOverride;
    if (override != null) {
      try {
        return await override();
      } on Object catch (e) {
        _log.fine('rounding query override failed: $e');
        return null;
      }
    }
    final sig = Platform.environment['HYPRLAND_INSTANCE_SIGNATURE'];
    if (sig == null || sig.isEmpty) return null;
    try {
      final result = await Process.run('hyprctl', const [
        'getoption',
        'decoration:rounding',
        '-j',
      ]).timeout(const Duration(milliseconds: 500));
      if (result.exitCode != 0) return null;
      return parseHyprctlRoundingJson(result.stdout as String);
    } on Object catch (e) {
      _log.fine('hyprctl rounding query failed: $e');
      return null;
    }
  }

  /// Releases filesystem watches, sockets, timers, and the stream controller.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    for (final sub in _fsSubs) {
      await sub.cancel();
    }
    _fsSubs.clear();
    await _socketSub?.cancel();
    _socketSub = null;
    _eventSocket?.destroy();
    _eventSocket = null;
    await _controller.close();
  }
}

/// Extracts `decoration:rounding`'s integer value from `hyprctl ... -j` output.
@visibleForTesting
int? parseHyprctlRoundingJson(String raw) {
  try {
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) {
      final value = decoded['int'];
      if (value is int) return value < 0 ? 0 : value;
      if (value is num) {
        final rounded = value.toInt();
        return rounded < 0 ? 0 : rounded;
      }
    }
  } on FormatException {
    return null;
  }
  return null;
}

/// Live Omarchy palette on Linux desktop sessions; `null` elsewhere or in tests.
final omarchyPaletteProvider = StreamProvider<OmarchyPalette?>((ref) {
  if (!Platform.isLinux || Platform.environment.containsKey('FLUTTER_TEST')) {
    return Stream<OmarchyPalette?>.value(null);
  }
  final watcher = OmarchyThemeWatcher();
  ref.onDispose(() => unawaited(watcher.dispose()));
  return watcher.stream;
});
