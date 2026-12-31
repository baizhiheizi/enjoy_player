/// Unified adaptive language, voice, and capture-options sheet for Craft.
library;

import 'dart:async';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/language_labels.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_switch.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_drag_handle.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_controller.dart';
import 'package:enjoy_player/features/craft/domain/craft_voice.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

Future<void> showCraftLanguageVoiceSheet({
  required BuildContext context,
  VoidCallback? onUpgradePro,
}) async {
  final asSheet =
      MediaQuery.sizeOf(context).width <
      EnjoyThemeTokens.of(context).breakpointCompact;
  await showEnjoyAdaptiveSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _CraftLanguageVoiceSheetBody(
      hostContext: context,
      asSheet: asSheet,
      onUpgradePro: onUpgradePro,
    ),
  );
}

class _CraftLanguageVoiceSheetBody extends ConsumerWidget {
  const _CraftLanguageVoiceSheetBody({
    required this.hostContext,
    required this.asSheet,
    this.onUpgradePro,
  });

  final BuildContext hostContext;
  final bool asSheet;
  final VoidCallback? onUpgradePro;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final state = ref.watch(craftEntriesControllerProvider);
    final ctrl = ref.read(craftEntriesControllerProvider.notifier);
    final choices = focusLanguageChoices(l10n);
    final content = SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        t.space16,
        asSheet ? 0 : t.space16,
        t.space16,
        t.space20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (asSheet) const PaddedSheetDragHandle(),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.craftLanguageAndVoiceTitle,
                  style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              EnjoyIconButton(
                icon: EnjoyIcons.close,
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                variant: EnjoyButtonVariant.ghost,
                size: asSheet ? t.iconButtonSizePhone : 36,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          SizedBox(height: t.space12),
          Text(
            l10n.craftTargetLanguageLabel,
            style: tt.labelSmall?.copyWith(
              color: t.ink3,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: t.space8),
          Wrap(
            spacing: t.space8,
            runSpacing: t.space8,
            children: [
              for (final choice in choices)
                _LanguageChip(
                  label: choice.label,
                  selected: choice.value == state.targetLanguage,
                  onTap: () => ctrl.setTargetLanguage(choice.value),
                ),
            ],
          ),
          SizedBox(height: t.space20),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.craftVoicePickerTitle,
                  style: tt.labelSmall?.copyWith(
                    color: t.ink3,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (state.isLoadingVoices) LoadingIcon(size: 14, color: t.ink3),
            ],
          ),
          SizedBox(height: t.space8),
          for (final voice in state.voices) ...[
            _VoiceOptionRow(
              voice: voice,
              selected: voice.id == state.activeVoice?.id,
              onTap: () {
                if (voice.isPro && !state.proUnlocked) {
                  Navigator.of(context).pop();
                  if (hostContext.mounted) {
                    AppNotice.info(
                      hostContext,
                      l10n.craftVoiceProLocked,
                      action: onUpgradePro == null
                          ? null
                          : (
                              label: l10n.subscriptionUpgradeShort,
                              onPressed: onUpgradePro!,
                            ),
                    );
                  }
                  return;
                }
                ctrl.setSelectedVoice(voice.id);
                Navigator.of(context).pop();
              },
            ),
            SizedBox(height: t.space8),
          ],
          SizedBox(height: t.space8),
          Divider(height: 1, color: t.line),
          SizedBox(height: t.space12),
          EnjoyPressable(
            key: const ValueKey('craft-sheet-review-toggle'),
            onTap: () => unawaited(ctrl.toggleReviewBeforeCraft()),
            borderRadius: BorderRadius.circular(t.radiusTile),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: t.space12,
                vertical: t.space12,
              ),
              decoration: ShapeDecoration(
                color: t.ground,
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(t.radiusTile),
                  side: BorderSide(color: t.line),
                ),
              ),
              child: Row(
                children: [
                  Icon(EnjoyIcons.eye, size: 16, color: t.ink2),
                  SizedBox(width: t.space12),
                  Expanded(
                    child: Text(
                      l10n.craftReviewBeforeTranslatingToggle,
                      style: tt.bodyMedium?.copyWith(
                        color: t.ink,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  SizedBox(width: t.space8),
                  EnjoySwitch(
                    value: state.reviewBeforeCraft,
                    onChanged: (_) => unawaited(ctrl.toggleReviewBeforeCraft()),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    if (!asSheet) return content;
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
        child: content,
      ),
    );
  }
}

class _LanguageChip extends StatelessWidget {
  const _LanguageChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return EnjoyPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(t.radiusControl),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: t.space12,
          vertical: t.space8,
        ),
        decoration: ShapeDecoration(
          color: selected ? t.brandSoft : t.sunk,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(t.radiusControl),
            side: BorderSide(color: selected ? t.brandInk : t.line),
          ),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: selected ? t.brandInk : t.ink2,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _VoiceOptionRow extends StatelessWidget {
  const _VoiceOptionRow({
    required this.voice,
    required this.selected,
    required this.onTap,
  });

  final CraftVoiceSpec voice;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    return EnjoyPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(t.radiusTile),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: t.space12,
          vertical: t.space12,
        ),
        decoration: ShapeDecoration(
          color: selected ? t.originalSoft : t.ground,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(t.radiusTile),
            side: BorderSide(color: selected ? t.originalLine : t.line),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    voice.label,
                    style: tt.bodyMedium?.copyWith(
                      color: t.ink,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    voice.locale,
                    style: tt.bodySmall?.copyWith(color: t.ink3),
                  ),
                ],
              ),
            ),
            if (voice.isPro) ...[
              Icon(EnjoyIcons.crown, size: 16, color: t.brandInk),
              SizedBox(width: t.space8),
            ],
            if (selected)
              Icon(EnjoyIcons.check, size: 18, color: t.originalInk),
          ],
        ),
      ),
    );
  }
}
