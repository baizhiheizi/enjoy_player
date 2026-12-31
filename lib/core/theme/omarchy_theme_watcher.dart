/// Live Omarchy theme and Hyprland corner-rounding watcher for Linux.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/theme/omarchy_palette.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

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
    this.environmentOverride,
  }) : _socketPathOverride = hyprlandEventSocketPathOverride;

  final Directory? currentDirOverride;
  final String? _socketPathOverride;
  final Future<int?> Function()? queryRoundingOverride;
  final bool? isLinuxOverride;
  final Map<String, String>? environmentOverride;

  Map<String, String> get _env => environmentOverride ?? Platform.environment;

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
    final home = _env['HOME'] ?? '/';
    final stateHome = _env['XDG_STATE_HOME'] ?? p.join(home, '.local', 'state');
    return Directory(p.join(stateHome, 'omarchy', 'current'));
  }

  String? get _eventSocketPath {
    if (_socketPathOverride != null) {
      return _socketPathOverride.isEmpty ? null : _socketPathOverride;
    }
    final sig = _env['HYPRLAND_INSTANCE_SIGNATURE'];
    final runtimeDir = _env['XDG_RUNTIME_DIR'];
    if (sig == null ||
        sig.isEmpty ||
        runtimeDir == null ||
        runtimeDir.isEmpty) {
      return null;
    }
    return p.join(runtimeDir, 'hypr', sig, '.socket2.sock');
  }

  /// Starts initial loading, filesystem watches, and Hyprland event listening.
  ///
  /// When running without an explicit [currentDirOverride], exits immediately
  /// without arming filesystem watches on non-Omarchy Linux desktops.
  Future<void> start() async {
    if (_started || _disposed) return;
    _started = true;
    if (!_isLinux) {
      _emitIfChanged(null);
      return;
    }

    if (!await _shouldActivate()) {
      _emitIfChanged(null);
      return;
    }
    if (_disposed) return;

    _rounding = await _fetchRounding() ?? 0;
    if (_disposed) return;
    await _reloadPalette();
    if (_disposed) return;
    await _armFileWatches();
    if (_disposed) return;
    unawaited(_connectEventSocket());
  }

  /// Number of active filesystem watch subscriptions (for testing).
  @visibleForTesting
  int get activeWatchCount => _fsSubs.length;

  Future<bool> _shouldActivate() async {
    if (currentDirOverride != null) return true;
    final sig = _env['HYPRLAND_INSTANCE_SIGNATURE'];
    if (sig != null && sig.isNotEmpty) return true;
    final home = _env['HOME'] ?? '/';
    final stateHome = _env['XDG_STATE_HOME'] ?? p.join(home, '.local', 'state');
    if (await Directory(p.join(stateHome, 'omarchy')).exists()) return true;
    final configHome = _env['XDG_CONFIG_HOME'] ?? p.join(home, '.config');
    return Directory(p.join(configHome, 'omarchy')).exists();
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
      final lightMarker = await File(p.join(themeDir.path, 'light.mode'))
          .exists();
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
      unawaited(_reloadAndRearm());
    });
  }

  Future<void> _reloadAndRearm() async {
    if (_disposed) return;
    await _armFileWatches();
    if (_disposed) return;
    await _reloadPalette();
  }

  Future<void> _armFileWatches() async {
    for (final sub in _fsSubs) {
      unawaited(sub.cancel());
    }
    _fsSubs.clear();

    final targets = <String>{};
    final current = _currentDir;
    final ancestor = await _nearestExistingAncestor(current);
    if (_disposed) return;
    if (ancestor != null) {
      targets.add(ancestor.path);
    }
    if (await current.exists()) {
      targets.add(current.path);
    }
    final themeDir = Directory(p.join(current.path, 'theme'));
    if (await themeDir.exists()) {
      try {
        targets.add(await themeDir.resolveSymbolicLinks());
      } on FileSystemException {
        targets.add(themeDir.path);
      }
    }
    if (_disposed) return;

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

  Future<Directory?> _nearestExistingAncestor(Directory target) async {
    var cursor = target;
    while (!await cursor.exists()) {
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
    if (!await socketFile.exists()) {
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
    final sig = _env['HYPRLAND_INSTANCE_SIGNATURE'];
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
