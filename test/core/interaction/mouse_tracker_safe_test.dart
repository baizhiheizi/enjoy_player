import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/core/interaction/mouse_tracker_safe.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('setValueNotifierOutsideMouseTracker applies on the next frame', (
    tester,
  ) async {
    final hover = ValueNotifier<bool>(false);
    addTearDown(hover.dispose);

    setValueNotifierOutsideMouseTracker(hover, true);
    expect(hover.value, isFalse);

    await tester.pump();
    expect(hover.value, isTrue);

    setValueNotifierOutsideMouseTracker(hover, false);
    expect(hover.value, isTrue);

    await tester.pump();
    expect(hover.value, isFalse);
  });

  testWidgets('runOutsideMouseTrackerIfMounted skips when not mounted', (
    tester,
  ) async {
    var ran = false;
    var mounted = true;

    runOutsideMouseTrackerIfMounted(() => mounted, () => ran = true);
    mounted = false;
    await tester.pump();
    expect(ran, isFalse);

    mounted = true;
    runOutsideMouseTrackerIfMounted(() => mounted, () => ran = true);
    await tester.pump();
    expect(ran, isTrue);
  });

  testWidgets(
    'setValueNotifierOutsideMouseTracker coalesces true then false in one frame',
    (tester) async {
      final hover = ValueNotifier<bool>(false);
      var notifications = 0;
      hover.addListener(() => notifications++);
      addTearDown(hover.dispose);

      setValueNotifierOutsideMouseTracker(hover, true);
      setValueNotifierOutsideMouseTracker(hover, false);
      expect(hover.value, isFalse);

      await tester.pump();
      expect(hover.value, isFalse);
      expect(notifications, 0);

      setValueNotifierOutsideMouseTracker(hover, true);
      setValueNotifierOutsideMouseTracker(hover, false);
      setValueNotifierOutsideMouseTracker(hover, true);
      await tester.pump();
      expect(hover.value, isTrue);
      expect(notifications, 1);
    },
  );
}
