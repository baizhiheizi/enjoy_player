@Tags(['perf'])
library;

import 'dart:io';

import 'package:drift/native.dart';
import 'package:enjoy_player/features/hotkeys/application/hotkey_command.dart';
import 'package:enjoy_player/features/hotkeys/application/hotkey_commands.dart';
import 'package:enjoy_player/features/hotkeys/application/hotkeys_ctrl.dart';
import 'package:enjoy_player/features/hotkeys/domain/hotkey_chord.dart';
import 'package:enjoy_player/features/hotkeys/domain/hotkey_definitions.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestCommand extends HotkeyCommand {
  _TestCommand(this.actionId, {this.gate = true});

  @override
  final String actionId;

  final bool gate;
  int executed = 0;

  @override
  bool canExecute(HotkeyCtx ctx) => gate;

  @override
  void execute(HotkeyCtx ctx) => executed++;
}

class _MutableHotkeysCtrl extends HotkeysCtrl {
  _MutableHotkeysCtrl(this._bindings);

  final Map<String, String> _bindings;
  int _rev = 0;

  @override
  Future<Map<String, String>> build() async =>
      Map<String, String>.from(_bindings);

  @override
  int get bindingsRevision => _rev;

  @override
  String effectiveKeys(String actionId) => _bindings[actionId] ?? '';

  void updateLocalBinding(String actionId, String keys) {
    _bindings[actionId] = keys;
    _rev++;
  }
}

KeyDownEvent _keyDown(LogicalKeyboardKey key) => KeyDownEvent(
  physicalKey: const PhysicalKeyboardKey(0x10000001),
  logicalKey: key,
  timeStamp: Duration.zero,
);

String? _linearDispatch({
  required KeyEvent event,
  required HotkeysCtrl ctrl,
  required HotkeyCtx ctx,
  required List<HotkeyCommand> commands,
  required bool macOs,
}) {
  if (event is! KeyDownEvent) return null;
  for (final command in commands) {
    final keys = ctrl.effectiveKeys(command.actionId);
    if (keys.isEmpty) continue;
    if (!hotkeyMatchesBinding(event, keys)) continue;
    if (!command.canExecute(ctx)) continue;
    command.execute(ctx);
    return command.actionId;
  }
  return null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('HotkeysCtrl bindingsRevision increments across mutations', () async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);

    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    await container.read(hotkeysCtrlProvider.future);
    final ctrl = container.read(hotkeysCtrlProvider.notifier);
    final rev0 = ctrl.bindingsRevision;

    await ctrl.setBinding('global.help', 'ctrl+h');
    final rev1 = ctrl.bindingsRevision;
    expect(rev1, greaterThan(rev0));

    await ctrl.resetBinding('global.help');
    final rev2 = ctrl.bindingsRevision;
    expect(rev2, greaterThan(rev1));

    await ctrl.resetAllBindings();
    final rev3 = ctrl.bindingsRevision;
    expect(rev3, greaterThan(rev2));
  });

  test(
    'HotkeysCtrl build catch path bumps bindingsRevision and invalidates dispatch index',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      var closed = false;
      addTearDown(() async {
        if (!closed) {
          await db.close();
        }
      });

      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      await container.read(hotkeysCtrlProvider.future);
      final ctrl = container.read(hotkeysCtrlProvider.notifier);
      expect(await ctrl.setBinding('player.togglePlay', 'k'), isTrue);
      final revBeforeError = ctrl.bindingsRevision;

      final ctx = HotkeyCtx(read: container.read);
      final cmd = _TestCommand('player.togglePlay', gate: true);
      final commands = [cmd];

      expect(
        dispatchHotkey(
          event: _keyDown(LogicalKeyboardKey.keyK),
          ctrl: ctrl,
          ctx: ctx,
          commands: commands,
        ),
        isTrue,
      );
      expect(cmd.executed, 1);
      expect(
        dispatchHotkey(
          event: _keyDown(LogicalKeyboardKey.space),
          ctrl: ctrl,
          ctx: ctx,
          commands: commands,
        ),
        isFalse,
      );

      closed = true;
      await db.close();
      container.invalidate(hotkeysCtrlProvider);
      final fallback = await container.read(hotkeysCtrlProvider.future);
      expect(fallback, isEmpty);
      expect(ctrl.bindingsRevision, greaterThan(revBeforeError));

      expect(
        dispatchHotkey(
          event: _keyDown(LogicalKeyboardKey.keyK),
          ctrl: ctrl,
          ctx: ctx,
          commands: commands,
        ),
        isFalse,
      );
      expect(
        dispatchHotkey(
          event: _keyDown(LogicalKeyboardKey.space),
          ctrl: ctrl,
          ctx: ctx,
          commands: commands,
        ),
        isTrue,
      );
      expect(cmd.executed, 2);
    },
  );

  test(
    'indexed dispatchHotkey matches linear scan across bindings, collisions, and macOS aliasing',
    () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final ctx = HotkeyCtx(read: container.read);

      final bindings = <String, String>{
        for (final d in hotkeyDefinitions) d.id: d.defaultKeys,
        'global.help': '{',
        'player.togglePlay': 'space',
        'craft.togglePlay': 'space',
        'global.search': 'ctrl+k',
      };
      final ctrl = _MutableHotkeysCtrl(bindings);
      final cCtrl = container.read(hotkeysCtrlProvider.notifier);
      expect(cCtrl, isNotNull);

      final indexedContainer = ProviderContainer(
        overrides: [hotkeysCtrlProvider.overrideWith(() => ctrl)],
      );
      addTearDown(indexedContainer.dispose);
      await indexedContainer.read(hotkeysCtrlProvider.future);
      final activeCtrl = indexedContainer.read(hotkeysCtrlProvider.notifier);

      final commandsIndexed = [
        _TestCommand('modal.close', gate: false),
        _TestCommand('craft.togglePlay', gate: false),
        _TestCommand('player.togglePlay', gate: true),
        _TestCommand('global.help', gate: true),
        _TestCommand('global.search', gate: true),
        _TestCommand('player.nextLine', gate: true),
      ];
      final commandsLinear = [
        _TestCommand('modal.close', gate: false),
        _TestCommand('craft.togglePlay', gate: false),
        _TestCommand('player.togglePlay', gate: true),
        _TestCommand('global.help', gate: true),
        _TestCommand('global.search', gate: true),
        _TestCommand('player.nextLine', gate: true),
      ];

      final events = <KeyDownEvent>[
        _keyDown(LogicalKeyboardKey.space),
        _keyDown(LogicalKeyboardKey.escape),
        _keyDown(LogicalKeyboardKey.braceLeft),
        _keyDown(LogicalKeyboardKey.arrowRight),
        _keyDown(LogicalKeyboardKey.keyK),
        _keyDown(LogicalKeyboardKey.keyZ),
        _keyDown(LogicalKeyboardKey.keyJ),
      ];

      for (final ev in events) {
        final hitIndexed = dispatchHotkey(
          event: ev,
          ctrl: activeCtrl,
          ctx: ctx,
          commands: commandsIndexed,
        );
        final hitLinear = _linearDispatch(
          event: ev,
          ctrl: activeCtrl,
          ctx: ctx,
          commands: commandsLinear,
          macOs: Platform.isMacOS,
        );
        expect(hitIndexed, hitLinear != null);
      }

      expect(commandsIndexed.map((c) => c.executed).toList(), [
        for (final c in commandsLinear) c.executed,
      ]);

      ctrl.updateLocalBinding('player.togglePlay', 'j');
      final hitAfterMut = dispatchHotkey(
        event: _keyDown(LogicalKeyboardKey.keyJ),
        ctrl: activeCtrl,
        ctx: ctx,
        commands: commandsIndexed,
      );
      expect(hitAfterMut, isTrue);
      expect(
        commandsIndexed
            .firstWhere((c) => c.actionId == 'player.togglePlay')
            .executed,
        2,
      );
    },
  );

  test(
    '10k-event hotkey dispatch A/B microbenchmark (indexed vs linear)',
    skip: 'Local-only microbenchmark; run with --run-skipped.',
    () async {
      final mode =
          Platform.environment['HOTKEY_DISPATCH_BENCH_MODE'] ?? 'indexed';
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      await container.read(hotkeysCtrlProvider.future);
      final ctrl = container.read(hotkeysCtrlProvider.notifier);
      final ctx = HotkeyCtx(read: container.read);

      final commands = [
        for (final d in hotkeyDefinitions) _TestCommand(d.id, gate: true),
      ];
      final events = [
        _keyDown(LogicalKeyboardKey.space),
        _keyDown(LogicalKeyboardKey.keyZ),
        _keyDown(LogicalKeyboardKey.arrowRight),
        _keyDown(LogicalKeyboardKey.keyQ),
        _keyDown(LogicalKeyboardKey.escape),
        _keyDown(LogicalKeyboardKey.keyW),
        _keyDown(LogicalKeyboardKey.comma),
        _keyDown(LogicalKeyboardKey.keyX),
      ];

      var hits = 0;
      void step(int i) {
        final ev = events[i & 7];
        if (mode == 'linear') {
          if (_linearDispatch(
                event: ev,
                ctrl: ctrl,
                ctx: ctx,
                commands: commands,
                macOs: Platform.isMacOS,
              ) !=
              null) {
            hits++;
          }
        } else {
          if (dispatchHotkey(
            event: ev,
            ctrl: ctrl,
            ctx: ctx,
            commands: commands,
          )) {
            hits++;
          }
        }
      }

      for (var i = 0; i < 500; i++) {
        step(i);
      }
      hits = 0;
      final sw = Stopwatch()..start();
      for (var i = 0; i < 10000; i++) {
        step(i);
      }
      sw.stop();

      // ignore: avoid_print
      print(
        'HOTKEY_DISPATCH_BENCH[$mode]: ${sw.elapsedMicroseconds} us for 10000 events '
        '(hits=$hits)',
      );
    },
  );
}
