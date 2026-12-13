/// Live capturing row shown in the Craft input dock while recording.
library;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_capture_meter.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/widgets/recording_elapsed_ticker.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class CraftCapturingRow extends StatefulWidget {
  const CraftCapturingRow({
    required this.amplitude,
    this.isLimitReached = false,
    required this.onCancel,
    required this.onStop,
    super.key,
  });

  final ValueListenable<double> amplitude;
  final bool isLimitReached;
  final VoidCallback onCancel;
  final VoidCallback onStop;

  @override
  State<CraftCapturingRow> createState() => _CraftCapturingRowState();
}

class _CraftCapturingRowState extends State<CraftCapturingRow>
    with TickerProviderStateMixin, RecordingElapsedTicker {
  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    return Row(
      children: [
        EnjoyIconButton(
          icon: EnjoyIcons.close,
          tooltip: l10n.craftCaptureCancel,
          variant: EnjoyButtonVariant.ghost,
          onPressed: widget.onCancel,
        ),
        SizedBox(width: t.space8),
        Expanded(
          child: Row(
            children: [
              Icon(EnjoyIcons.waveformFill, size: 18, color: t.youInk),
              SizedBox(width: t.space8),
              Expanded(
                child: ValueListenableBuilder<double>(
                  valueListenable: widget.amplitude,
                  builder: (context, amplitudeDb, _) {
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(t.radiusFull),
                      child: LinearProgressIndicator(
                        value: craftCaptureLevelFromDb(amplitudeDb),
                        minHeight: 6,
                        color: t.you,
                        backgroundColor: t.sunk,
                      ),
                    );
                  },
                ),
              ),
              SizedBox(width: t.space8),
              ValueListenableBuilder<int>(
                valueListenable: elapsedTenths,
                builder: (context, tenths, _) {
                  return Text(
                    formatCraftCaptureElapsed(
                      tenths,
                      isLimitReached: widget.isLimitReached,
                    ),
                    style: enjoyMonoStyle(
                      context,
                      size: 12,
                      weight: FontWeight.w600,
                      color: t.youInk,
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        SizedBox(width: t.space8),
        EnjoyButton.brand(
          size: EnjoyButtonSize.small,
          icon: EnjoyIcons.stop,
          onPressed: widget.onStop,
          child: Text(l10n.craftCaptureStop),
        ),
      ],
    );
  }
}
