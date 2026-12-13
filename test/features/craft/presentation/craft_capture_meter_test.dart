import 'package:enjoy_player/features/craft/presentation/widgets/craft_capture_meter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('craftCaptureLevelFromDb', () {
    test('clamps silence to the meter floor and loud input to full', () {
      expect(craftCaptureLevelFromDb(-60), 0.15);
      expect(craftCaptureLevelFromDb(-120), 0.15);
      expect(craftCaptureLevelFromDb(-30), 0.5);
      expect(craftCaptureLevelFromDb(0), 1.0);
      expect(craftCaptureLevelFromDb(12), 1.0);
    });
  });

  group('formatCraftCaptureElapsed', () {
    test('formats tenths as m:ss against the 60 second cap', () {
      expect(
        formatCraftCaptureElapsed(0, isLimitReached: false),
        '0:00 / 1:00',
      );
      expect(
        formatCraftCaptureElapsed(95, isLimitReached: false),
        '0:09 / 1:00',
      );
      expect(
        formatCraftCaptureElapsed(600, isLimitReached: false),
        '1:00 / 1:00',
      );
      expect(
        formatCraftCaptureElapsed(900, isLimitReached: false),
        '1:00 / 1:00',
      );
    });

    test('limit reached pins the label at the cap', () {
      expect(
        formatCraftCaptureElapsed(120, isLimitReached: true),
        '1:00 / 1:00',
      );
    });
  });
}
