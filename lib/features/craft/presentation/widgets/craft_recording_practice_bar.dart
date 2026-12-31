/// Live recording practice bar shown while a Craft Mini-Echo take records.
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/widgets/recording_elapsed_ticker.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class CraftRecordingPracticeBar extends StatefulWidget {
  const CraftRecordingPracticeBar({
    required this.onCancel,
    required this.onStop,
    super.key,
  });

  final VoidCallback onCancel;
  final VoidCallback onStop;

  @override
  State<CraftRecordingPracticeBar> createState() =>
      _CraftRecordingPracticeBarState();
}

class _CraftRecordingPracticeBarState extends State<CraftRecordingPracticeBar>
    with TickerProviderStateMixin, RecordingElapsedTicker {
  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: EdgeInsets.symmetric(horizontal: t.space8, vertical: 4),
      decoration: ShapeDecoration(
        color: t.youSoft,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(t.radiusTile),
          side: BorderSide(color: t.youLine),
        ),
      ),
      child: Row(
        children: [
          Tooltip(
            message: l10n.craftCaptureCancel,
            child: EnjoyPressable(
              onTap: widget.onCancel,
              borderRadius: BorderRadius.circular(20),
              semanticsLabel: l10n.craftCaptureCancel,
              child: Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: t.paper,
                  shape: BoxShape.circle,
                ),
                child: Icon(EnjoyIcons.close, size: 16, color: t.ink2),
              ),
            ),
          ),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(EnjoyIcons.waveformFill, size: 17, color: t.youInk),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    l10n.craftRecordingLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: t.youInk,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ValueListenableBuilder<int>(
                  valueListenable: elapsedTenths,
                  builder: (context, tenths, _) => Text(
                    '${(tenths / 10).toStringAsFixed(1)}s',
                    style: enjoyMonoStyle(
                      context,
                      size: 12.5,
                      weight: FontWeight.w600,
                      color: t.youInk,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Tooltip(
            message: l10n.craftCaptureStop,
            child: EnjoyPressable(
              onTap: widget.onStop,
              borderRadius: BorderRadius.circular(t.radiusFull),
              pressedScale: 0.94,
              semanticsLabel: l10n.craftCaptureStop,
              child: Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: ShapeDecoration(
                  color: t.you,
                  shape: const StadiumBorder(),
                  shadows: t.shadowRecordButton,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(EnjoyIcons.stop, size: 14, color: t.onYou),
                    const SizedBox(width: 6),
                    Text(
                      l10n.craftCaptureStop,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: t.onYou,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
