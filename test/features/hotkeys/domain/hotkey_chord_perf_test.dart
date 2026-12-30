@Tags(['perf'])
library;

import 'package:enjoy_player/features/hotkeys/domain/hotkey_chord.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

KeyDownEvent _keyDown(LogicalKeyboardKey key, [String? character]) {
  return KeyDownEvent(
    physicalKey: const PhysicalKeyboardKey(0),
    logicalKey: key,
    character: character,
    timeStamp: Duration.zero,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(resetParseHotkeyMemoForTest);

  test(
    'parseHotkeyString matches uncached parse across bindings and memoizes',
    () {
      const bindings = [
        'space',
        'ctrl+a',
        'control+shift+k',
        'cmd+alt+s',
        'meta+ctrl+shift+alt+f12',
        '{',
        '}',
        '  CTRL+Slash  ',
        '/',
        'arrowleft',
        'comma',
        'period',
        'escape',
        'enter',
        'a+ctrl+b',
      ];

      for (final binding in bindings) {
        final expected = parseHotkeyStringUncached(binding);
        final actual = parseHotkeyString(binding);
        expect(actual.ctrl, expected.ctrl);
        expect(actual.shift, expected.shift);
        expect(actual.alt, expected.alt);
        expect(actual.meta, expected.meta);
        expect(actual.mainToken, expected.mainToken);
        expect(actual.canonical, expected.canonical);
      }

      resetParseHotkeyMemoForTest();
      final event = _keyDown(LogicalKeyboardKey.keyJ, 'j');
      for (var round = 0; round < 50; round++) {
        for (final binding in bindings) {
          hotkeyMatchesBinding(event, binding);
        }
      }
      expect(debugHotkeyParseCount, bindings.length);
    },
  );

  test(
    '10k-event hotkeyMatchesBinding dispatch microbenchmark',
    skip: 'Local-only microbenchmark; run with --run-skipped.',
    () {
      const bindings = [
        'space',
        'ctrl+a',
        'ctrl+shift+k',
        'alt+enter',
        'meta+s',
        'escape',
        'arrowleft',
        'arrowright',
        'arrowup',
        'arrowdown',
        'comma',
        'period',
        '{',
        '}',
        '/',
        'f1',
        'f5',
        'ctrl+f12',
        'shift+tab',
        'backspace',
        'delete',
        'minus',
        'equal',
        'semicolon',
        'bracketleft',
        'bracketright',
        'backslash',
        'ctrl+alt+p',
        'ctrl+shift+r',
        'ctrl+k',
      ];
      final events = [
        _keyDown(LogicalKeyboardKey.keyJ, 'j'),
        _keyDown(LogicalKeyboardKey.space, ' '),
        _keyDown(LogicalKeyboardKey.slash, '/'),
      ];

      for (var i = 0; i < 100; i++) {
        for (final binding in bindings) {
          hotkeyMatchesBinding(events[i % events.length], binding);
        }
      }
      resetParseHotkeyMemoForTest();

      var matched = 0;
      final sw = Stopwatch()..start();
      for (var i = 0; i < 10000; i++) {
        final ev = events[i % events.length];
        for (final binding in bindings) {
          if (hotkeyMatchesBinding(ev, binding)) matched++;
        }
      }
      sw.stop();
      // ignore: avoid_print
      print(
        'hotkeyMatchesBinding 10k x ${bindings.length}: '
        '${sw.elapsedMilliseconds}ms (parses=$debugHotkeyParseCount, hits=$matched)',
      );
      expect(debugHotkeyParseCount, bindings.length);
      expect(sw.elapsedMilliseconds, lessThan(2000));
    },
  );
}
