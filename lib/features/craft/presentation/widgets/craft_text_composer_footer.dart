/// Inline dictation status, error banner, and footer for the Craft composer sheet.
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_capture_meter.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_failure_card.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

class CraftComposerDictationNotices extends StatelessWidget {
  const CraftComposerDictationNotices({
    required this.error,
    this.failure,
    required this.isDictating,
    required this.isPreparing,
    this.elapsedSeconds,
    this.maxSeconds = craftCaptureLimitSeconds,
    this.onCancelDictation,
    super.key,
  });

  final String? error;
  final CraftFailure? failure;
  final bool isDictating;
  final bool isPreparing;
  final ValueListenable<int>? elapsedSeconds;
  final int maxSeconds;
  final VoidCallback? onCancelDictation;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (failure != null) ...[
          SizedBox(height: t.space8),
          Container(
            padding: EdgeInsets.all(t.space12),
            decoration: craftFailureSurfaceDecoration(context, failure!),
            child: CraftInlineFailure(failure: failure!, l10n: l10n),
          ),
        ] else if (error != null) ...[
          SizedBox(height: t.space8),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: t.space12,
              vertical: t.space8,
            ),
            decoration: ShapeDecoration(
              color: Theme.of(context).colorScheme.errorContainer,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(t.radiusControl),
              ),
            ),
            child: Text(error!, style: tt.bodySmall?.copyWith(color: t.danger)),
          ),
        ],
        if (isDictating || isPreparing) ...[
          SizedBox(height: t.space8),
          Container(
            key: const ValueKey('craft-composer-dictation-status'),
            padding: EdgeInsetsDirectional.fromSTEB(
              t.space12,
              t.space4,
              t.space4,
              t.space4,
            ),
            decoration: ShapeDecoration(
              color: isDictating ? t.youSoft : t.brandSoft,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(t.radiusControl),
              ),
            ),
            child: Row(
              children: [
                if (isPreparing)
                  LoadingIcon(size: 14, color: t.brandInk)
                else
                  Icon(EnjoyIcons.micFill, size: 14, color: t.youInk),
                SizedBox(width: t.space8),
                Expanded(
                  child: Text(
                    isPreparing
                        ? l10n.craftPreparingDraftStatus
                        : l10n.craftRecordingLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tt.bodySmall?.copyWith(
                      color: isDictating ? t.youInk : t.brandInk,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                if (isDictating && elapsedSeconds != null) ...[
                  SizedBox(width: t.space8),
                  ValueListenableBuilder<int>(
                    valueListenable: elapsedSeconds!,
                    builder: (context, secs, _) => Text(
                      '${formatCraftClock(secs)} / ${formatCraftClock(maxSeconds)}',
                      key: const ValueKey('craft-composer-dictation-timer'),
                      style: enjoyMonoStyle(
                        context,
                        size: 11.5,
                        weight: FontWeight.w600,
                        color: t.youInk,
                      ),
                    ),
                  ),
                ],
                if (isDictating && onCancelDictation != null) ...[
                  SizedBox(width: t.space4),
                  EnjoyIconButton(
                    key: const ValueKey('craft-composer-dictation-cancel'),
                    icon: EnjoyIcons.close,
                    tooltip: l10n.craftCaptureCancel,
                    variant: EnjoyButtonVariant.ghost,
                    size: 36,
                    onPressed: onCancelDictation,
                  ),
                ] else
                  SizedBox(width: t.space8, height: 36),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class CraftComposerFooter extends StatelessWidget {
  const CraftComposerFooter({
    required this.isLong,
    required this.charCount,
    required this.isDictating,
    required this.isPreparing,
    required this.bottomPadding,
    required this.onPaste,
    required this.onToggleDictation,
    super.key,
  });

  static const int _charCountRevealThreshold = 180;

  final bool isLong;
  final int charCount;
  final bool isDictating;
  final bool isPreparing;
  final double bottomPadding;
  final VoidCallback onPaste;
  final VoidCallback onToggleDictation;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final showInlineCharCount =
        !isLong && charCount >= _charCountRevealThreshold;
    final micTooltip = isDictating
        ? l10n.craftCaptureStop
        : l10n.craftVoiceLabel;
    final micIconColor = isPreparing
        ? t.ink3
        : (isDictating ? t.youInk : t.ink2);
    final motionDuration = enjoyMotionDuration(context, t.motionFast);

    return Container(
      padding: EdgeInsetsDirectional.fromSTEB(
        t.space12,
        t.space4,
        t.space16,
        bottomPadding + t.space4,
      ),
      decoration: BoxDecoration(
        color: t.ground,
        border: Border(top: BorderSide(color: t.line)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedSize(
            duration: motionDuration,
            curve: EnjoyThemeTokens.ease,
            alignment: AlignmentDirectional.topStart,
            child: AnimatedSwitcher(
              duration: motionDuration,
              switchInCurve: EnjoyThemeTokens.ease,
              switchOutCurve: EnjoyThemeTokens.ease,
              child: isLong
                  ? Padding(
                      key: const ValueKey('craft-composer-long-hint'),
                      padding: EdgeInsetsDirectional.fromSTEB(
                        t.space4,
                        t.space8,
                        0,
                        t.space4,
                      ),
                      child: Row(
                        children: [
                          Icon(EnjoyIcons.info, size: 14, color: t.originalInk),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              l10n.craftLongTextHint,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: tt.bodySmall?.copyWith(
                                color: t.originalInk,
                              ),
                            ),
                          ),
                          SizedBox(width: t.space8),
                          Text(
                            '$charCount',
                            key: const ValueKey('craft-composer-char-count'),
                            style: enjoyMonoStyle(
                              context,
                              size: 11.5,
                              weight: FontWeight.w500,
                              color: t.originalInk,
                            ),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(
                      key: ValueKey('craft-composer-long-hint-empty'),
                    ),
            ),
          ),
          Row(
            children: [
              EnjoyButton.ghost(
                size: EnjoyButtonSize.small,
                icon: EnjoyIcons.paste,
                onPressed: onPaste,
                child: Text(
                  l10n.craftPasteFromClipboard,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              SizedBox(width: t.space4),
              Tooltip(
                message: micTooltip,
                child: EnjoyPressable(
                  key: const ValueKey('craft-composer-mic'),
                  onTap: isPreparing ? null : onToggleDictation,
                  borderRadius: BorderRadius.circular(t.radiusControl),
                  semanticsLabel: micTooltip,
                  child: Container(
                    width: t.controlHeightSm,
                    height: t.controlHeightSm,
                    decoration: ShapeDecoration(
                      color: isDictating ? t.youSoft : Colors.transparent,
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(t.radiusControl),
                        side: isDictating
                            ? BorderSide(color: t.youLine)
                            : BorderSide.none,
                      ),
                    ),
                    child: Center(
                      widthFactor: 1,
                      heightFactor: 1,
                      child: Icon(
                        isDictating ? EnjoyIcons.stop : EnjoyIcons.micFill,
                        size: 16,
                        color: micIconColor,
                      ),
                    ),
                  ),
                ),
              ),
              const Spacer(),
              if (showInlineCharCount)
                Text(
                  '$charCount',
                  key: const ValueKey('craft-composer-char-count'),
                  style: enjoyMonoStyle(
                    context,
                    size: 11.5,
                    weight: FontWeight.w500,
                    color: t.ink3,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
