/// Compact Duet top bar for the Craft workbench: title, IPA toggle,
/// unified language/voice capsule, and desktop Daily Echo action.
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/presentation/language_labels.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/features/craft/domain/craft_voice.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class CraftTopBar extends StatelessWidget {
  const CraftTopBar({
    required this.isWide,
    this.showBackButton,
    this.horizontalInset,
    required this.targetLanguage,
    required this.activeVoice,
    required this.showIpa,
    required this.todayCount,
    required this.isDailyEchoActive,
    required this.onBack,
    required this.onToggleIpa,
    required this.onPickLanguageVoice,
    this.onEchoToday,
    super.key,
  });

  final bool isWide;
  final bool? showBackButton;
  final double? horizontalInset;
  final String targetLanguage;
  final CraftVoiceSpec? activeVoice;
  final bool showIpa;
  final int todayCount;
  final bool isDailyEchoActive;
  final VoidCallback onBack;
  final VoidCallback onToggleIpa;
  final VoidCallback onPickLanguageVoice;
  final VoidCallback? onEchoToday;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final fullVoiceSummary =
        activeVoice?.label ?? focusLanguageLabel(l10n, targetLanguage);
    final voiceSummary = isWide
        ? fullVoiceSummary
        : (activeVoice?.compactLabel ??
              focusLanguageLabel(l10n, targetLanguage));
    final showBack = showBackButton ?? !isWide;
    final startPad = isWide
        ? (horizontalInset ?? t.space24)
        : (showBack ? t.space8 : t.space16);
    final endPad = isWide ? (horizontalInset ?? t.space24) : t.space16;
    final voiceMaxWidth = isWide ? 220.0 : (showBack ? 124.0 : 138.0);

    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: isWide ? 56 : 52),
      child: Container(
        padding: EdgeInsetsDirectional.fromSTEB(
          startPad,
          t.space8,
          endPad,
          t.space8,
        ),
        decoration: BoxDecoration(
          color: t.ground,
          border: Border(bottom: BorderSide(color: t.line)),
        ),
        child: Row(
          children: [
            if (showBack) ...[
              EnjoyIconButton(
                icon: EnjoyIcons.backDirectional,
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                variant: EnjoyButtonVariant.ghost,
                size: t.iconButtonSizePhone,
                onPressed: onBack,
              ),
              const SizedBox(width: 2),
            ],
            Expanded(
              child: Text(
                l10n.craftScreenTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: enjoyDisplayStyle(
                  context,
                  size: isWide ? 24 : 20,
                  color: t.ink,
                ),
              ),
            ),
            SizedBox(width: t.space8),
            Tooltip(
              message: l10n.craftIpaToggleTooltip,
              child: EnjoyPressable(
                key: const ValueKey('craft-ipa-toggle'),
                onTap: onToggleIpa,
                borderRadius: BorderRadius.circular(t.radiusFull),
                selected: showIpa,
                semanticsLabel: l10n.craftIpaToggleTooltip,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 34),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    alignment: Alignment.center,
                    decoration: ShapeDecoration(
                      color: showIpa ? t.brandSoft : t.paper,
                      shape: StadiumBorder(
                        side: BorderSide(
                          color: showIpa
                              ? t.brandInk.withValues(alpha: 0.35)
                              : t.line,
                        ),
                      ),
                    ),
                    child: Text(
                      'IPA',
                      style: enjoyMonoStyle(
                        context,
                        size: 11.5,
                        weight: FontWeight.w600,
                        color: showIpa ? t.brandInk : t.ink3,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(width: t.space8),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: voiceMaxWidth,
                minHeight: 34,
              ),
              child: Tooltip(
                message: fullVoiceSummary,
                child: EnjoyPressable(
                  key: const ValueKey('craft-lang-voice-pill'),
                  onTap: onPickLanguageVoice,
                  borderRadius: BorderRadius.circular(t.radiusFull),
                  semanticsLabel: fullVoiceSummary,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: ShapeDecoration(
                      color: t.paper,
                      shape: StadiumBorder(side: BorderSide(color: t.line)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(EnjoyIcons.volume, size: 13, color: t.ink3),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            voiceSummary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  color: t.ink2,
                                  fontWeight: FontWeight.w500,
                                ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(EnjoyIcons.chevronDown, size: 13, color: t.ink3),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (isWide && onEchoToday != null && !isDailyEchoActive) ...[
              SizedBox(width: t.space8),
              CraftDailyEchoPill(
                label: l10n.craftEchoToday(todayCount),
                onTap: onEchoToday!,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class CraftDailyEchoPill extends StatelessWidget {
  const CraftDailyEchoPill({
    required this.label,
    required this.onTap,
    super.key,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return EnjoyPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(t.radiusFull),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 30),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: ShapeDecoration(
            color: t.youSoft,
            shape: StadiumBorder(side: BorderSide(color: t.youLine)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(EnjoyIcons.repeat, size: 13, color: t.youInk),
              const SizedBox(width: 5),
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: t.youInk, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
