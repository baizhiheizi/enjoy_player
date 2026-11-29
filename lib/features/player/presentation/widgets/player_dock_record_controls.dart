/// Record and play-pause primitives for the Duet player dock (ADR-0093).
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/onboarding/domain/onboarding_tip_id.dart';
import 'package:enjoy_player/features/onboarding/presentation/onboarding_target.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

/// Inner dot glyph drawn at the center of a [`DockRecordRing`].
enum DockRecordDotShape {
  /// Circular dot: the Echo record toggle.
  circle,

  /// Rounded-square dot: the recording-mode Stop button.
  stopSquare,
}

/// Colored "you" disk with a centered [dotShape] glyph. The caller supplies
/// the larger hit target that wraps this ring.
class DockRecordRing extends StatelessWidget {
  const DockRecordRing({
    required this.diskSize,
    required this.dotShape,
    super.key,
  });

  static const double dotSize = 16;
  static const double stopDotCornerRadius = 4;

  /// Diameter of the colored disk, in logical pixels.
  final double diskSize;

  final DockRecordDotShape dotShape;

  BoxDecoration _dotDecoration(Color color) => switch (dotShape) {
    DockRecordDotShape.circle => BoxDecoration(
      color: color,
      shape: BoxShape.circle,
    ),
    DockRecordDotShape.stopSquare => BoxDecoration(
      color: color,
      borderRadius: const BorderRadius.all(
        Radius.circular(stopDotCornerRadius),
      ),
    ),
  };

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return Container(
      width: diskSize,
      height: diskSize,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: t.you,
        shape: const CircleBorder(),
        shadows: t.shadowRecordButton,
      ),
      child: Container(
        width: dotSize,
        height: dotSize,
        decoration: _dotDecoration(t.onYou),
      ),
    );
  }
}

/// Round "you" record button (Echo mode).
class DockRecordButton extends StatelessWidget {
  const DockRecordButton({
    required this.phone,
    required this.onToggle,
    super.key,
  });

  final bool phone;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final size = phone ? t.recordButtonSizePhone : t.recordButtonSize;
    return OnboardingTarget(
      tipId: OnboardingTipId.playerRecord,
      onTargetAction: onToggle,
      child: Tooltip(
        message: l10n.hotkeysDescToggleRecording,
        child: EnjoyPressable(
          onTap: onToggle,
          borderRadius: BorderRadius.circular(size / 2),
          pressedScale: 0.94,
          child: SizedBox(
            width: size,
            height: size,
            child: Center(
              child: DockRecordRing(
                diskSize: size - (phone ? 4 : 12),
                dotShape: DockRecordDotShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Echo dock play / pause control: soft-blue circle on phones, paper pill in
/// the desktop sunk group.
class DockPlayPausePill extends StatelessWidget {
  const DockPlayPausePill({
    required this.phone,
    required this.playing,
    required this.onToggle,
    super.key,
  });

  final bool phone;
  final bool playing;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    return Tooltip(
      message: l10n.hotkeysDescTogglePlay,
      child: EnjoyPressable(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(
          phone ? t.originalButtonPhoneSize / 2 : t.originalPillHeight / 2,
        ),
        pressedScale: 0.96,
        child: phone
            ? Container(
                width: t.originalButtonPhoneSize,
                height: t.originalButtonPhoneSize,
                decoration: BoxDecoration(
                  color: t.originalSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  playing ? EnjoyIcons.pause : EnjoyIcons.play,
                  size: 20,
                  color: t.originalInk,
                ),
              )
            : Container(
                width: t.originalPillWidth,
                height: t.originalPillHeight,
                padding: const EdgeInsets.only(left: 8),
                decoration: ShapeDecoration(
                  color: t.paper,
                  shape: const StadiumBorder(),
                  shadows: t.shadowLift,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: t.originalSoft,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        playing ? EnjoyIcons.pause : EnjoyIcons.play,
                        size: 14,
                        color: t.originalInk,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        playing ? l10n.pause : l10n.play,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: t.originalInk,
                            ),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                ),
              ),
      ),
    );
  }
}
