import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _LifecycleProbe extends StatefulWidget {
  const _LifecycleProbe({required this.tracker});

  final _LifecycleTracker tracker;

  @override
  State<_LifecycleProbe> createState() => _LifecycleProbeState();
}

class _LifecycleTracker {
  int initCount = 0;
  int disposeCount = 0;
  State<_LifecycleProbe>? lastState;
}

class _LifecycleProbeState extends State<_LifecycleProbe> {
  @override
  void initState() {
    super.initState();
    widget.tracker.initCount++;
    widget.tracker.lastState = this;
  }

  @override
  void dispose() {
    widget.tracker.disposeCount++;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return const SizedBox(width: 80, height: 40, child: Text('Probe'));
  }
}

Widget _wrap(Widget child) {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF7B61FF),
    brightness: Brightness.dark,
  );
  return MaterialApp(
    theme: ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      extensions: [EnjoyThemeTokens.build(scheme)],
    ),
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  testWidgets(
    'EnjoyPressable preserves stateful child across hover, press, focus, and settle',
    (tester) async {
      final tracker = _LifecycleTracker();
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        _wrap(
          EnjoyPressable(
            focusNode: focusNode,
            onTap: () {},
            child: _LifecycleProbe(tracker: tracker),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final initialState = tracker.lastState;
      expect(initialState, isNotNull);
      expect(tracker.initCount, 1);
      expect(tracker.disposeCount, 0);

      void expectSameState() {
        expect(tracker.initCount, 1);
        expect(tracker.disposeCount, 0);
        expect(identical(tracker.lastState, initialState), isTrue);
        expect(initialState!.mounted, isTrue);
      }

      final center = tester.getCenter(find.byType(EnjoyPressable));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer();

      await mouse.moveTo(center);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      expectSameState();

      await tester.pumpAndSettle();
      expectSameState();

      await mouse.down(center);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      expectSameState();

      await tester.pumpAndSettle();
      expectSameState();

      await mouse.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      expectSameState();

      await tester.pumpAndSettle();
      expectSameState();

      focusNode.requestFocus();
      await tester.pump();
      expectSameState();

      focusNode.unfocus();
      await tester.pump();
      expectSameState();

      await mouse.moveTo(const Offset(1, 1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      expectSameState();

      await tester.pumpAndSettle();
      expectSameState();
    },
  );
}
