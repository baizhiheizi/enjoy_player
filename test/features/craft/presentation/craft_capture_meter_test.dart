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
    test('formats tenths as m:ss against the default 180 second cap', () {
      expect(
        formatCraftCaptureElapsed(0, isLimitReached: false),
        '0:00 / 3:00',
      );
      expect(
        formatCraftCaptureElapsed(95, isLimitReached: false),
        '0:09 / 3:00',
      );
      expect(
        formatCraftCaptureElapsed(1800, isLimitReached: false),
        '3:00 / 3:00',
      );
      expect(
        formatCraftCaptureElapsed(2100, isLimitReached: false),
        '3:00 / 3:00',
      );
    });

    test('supports custom 600 second cap and pins limit reached label', () {
      expect(
        formatCraftCaptureElapsed(1200, isLimitReached: false, maxSeconds: 600),
        '2:00 / 10:00',
      );
      expect(
        formatCraftCaptureElapsed(120, isLimitReached: true),
        '3:00 / 3:00',
      );
      expect(
        formatCraftCaptureElapsed(120, isLimitReached: true, maxSeconds: 600),
        '10:00 / 10:00',
      );
    });

    test('near-limit, extend hint, and live ASR cost helpers match rules', () {
      expect(isCraftNearLimit(0, 180), isFalse);
      expect(isCraftNearLimit(159, 180), isFalse);
      expect(isCraftNearLimit(160, 180), isTrue);
      expect(
        shouldShowCraftExtendHint(
          hasExtendedVoiceLimit: false,
          maxSeconds: 180,
          elapsedSeconds: 150,
        ),
        isTrue,
      );
      expect(
        shouldShowCraftExtendHint(
          hasExtendedVoiceLimit: true,
          maxSeconds: 180,
          elapsedSeconds: 165,
        ),
        isFalse,
      );
      expect(estimateCraftLiveAsrCredits(60, 640), 0);
      expect(estimateCraftLiveAsrCredits(61, 640), 651);
      expect(estimateCraftLiveAsrCredits(120, 640), 1280);
    });
  });
}
