/// Settings rows for customizing shortcuts (Drift-backed via [HotkeysCtrl]).
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_icon_tile.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/settings_row.dart';
import 'package:enjoy_player/core/theme/widgets/settings_search_input.dart';
import 'package:enjoy_player/features/hotkeys/application/hotkeys_ctrl.dart';
import 'package:enjoy_player/features/hotkeys/domain/hotkey_chord.dart';
import 'package:enjoy_player/features/hotkeys/domain/hotkey_definition.dart';
import 'package:enjoy_player/features/hotkeys/domain/hotkey_definitions.dart';
import 'package:enjoy_player/features/hotkeys/presentation/hotkey_capture_dialog.dart';
import 'package:enjoy_player/features/hotkeys/presentation/hotkeys_description.dart';
import 'package:enjoy_player/features/hotkeys/presentation/hotkeys_filter.dart';
import 'package:enjoy_player/features/hotkeys/presentation/widgets/hotkey_row.dart';
import 'package:enjoy_player/features/hotkeys/presentation/widgets/kbd_chip.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class HotkeysSettingsSection extends ConsumerStatefulWidget {
  const HotkeysSettingsSection({this.header, this.padding, super.key});

  final Widget? header;
  final EdgeInsetsGeometry? padding;

  @override
  ConsumerState<HotkeysSettingsSection> createState() =>
      _HotkeysSettingsSectionState();
}

class _HotkeysSettingsSectionState
    extends ConsumerState<HotkeysSettingsSection> {
  final _filter = TextEditingController();

  @override
  void dispose() {
    _filter.dispose();
    super.dispose();
  }

  (IconData, EnjoyIconTileTone) _scopeIcon(HotkeyScope scope) =>
      switch (scope) {
        HotkeyScope.global => (EnjoyIcons.command, EnjoyIconTileTone.brand),
        HotkeyScope.player => (
          EnjoyIcons.playCircle,
          EnjoyIconTileTone.original,
        ),
        HotkeyScope.library => (EnjoyIcons.library, EnjoyIconTileTone.neutral),
        HotkeyScope.craft => (EnjoyIcons.pencil, EnjoyIconTileTone.neutral),
        HotkeyScope.modal => (EnjoyIcons.keyboard, EnjoyIconTileTone.neutral),
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;

    ref.watch(hotkeysCtrlProvider);
    final ctrl = ref.read(hotkeysCtrlProvider.notifier);

    String? findConflictingAction(String actionId, String chord) {
      for (final other in hotkeyDefinitions) {
        if (other.id == actionId) continue;
        final otherBinding = ctrl.effectiveKeys(other.id);
        if (hotkeyBindingsConflict(chord, otherBinding)) {
          return hotkeyDescription(l10n, other);
        }
      }
      return null;
    }

    Future<void> editBinding(HotkeyDefinition def) async {
      final chord = await showEnjoyDialog<String>(
        context: context,
        builder: (ctx) => HotkeyCaptureDialog(
          actionLabel: hotkeyDescription(l10n, def),
          currentBinding: ctrl.effectiveKeys(def.id),
          conflictLabelFor: (candidate) =>
              findConflictingAction(def.id, candidate),
        ),
      );
      if (chord == null || !context.mounted) return;
      final ok = await ctrl.setBinding(def.id, chord);
      if (!context.mounted) return;
      if (!ok) {
        AppNotice.error(context, l10n.hotkeysConflictError);
      }
    }

    final customizableDefs = [
      for (final d in hotkeyDefinitions)
        if (d.customizable) d,
    ];

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _filter,
      builder: (context, filterValue, _) {
        final query = filterValue.text;
        final groups = hotkeyScopeGroups(
          customizableDefs,
          query: query,
          l10n: l10n,
          effectiveKeys: ctrl.effectiveKeys,
        );

        final searchField = SettingsSearchInput(
          controller: _filter,
          hint: l10n.hotkeysFilterHint,
          clearTooltip: l10n.settingsSearchClear,
          hasQuery: query.isNotEmpty,
          onChanged: (_) {},
          onClear: _filter.clear,
        );

        final topItemCount = (widget.header != null ? 1 : 0) + 1;
        final bodyItemCount = groups.isEmpty ? 1 : groups.length;

        return ListView.builder(
          padding: widget.padding ?? EdgeInsets.zero,
          itemCount: topItemCount + bodyItemCount,
          itemBuilder: (context, index) {
            if (widget.header != null && index == 0) {
              return widget.header!;
            }
            final searchIndex = widget.header != null ? 1 : 0;
            if (index == searchIndex) {
              return Padding(
                padding: EdgeInsets.only(bottom: t.space16),
                child: searchField,
              );
            }
            if (groups.isEmpty) {
              return Padding(
                padding: EdgeInsets.symmetric(vertical: t.space24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l10n.hotkeysHelpEmpty,
                      style: tt.bodyMedium?.copyWith(color: t.ink3),
                    ),
                    if (query.isNotEmpty) ...[
                      SizedBox(height: t.space12),
                      EnjoyButton.secondary(
                        size: EnjoyButtonSize.small,
                        onPressed: _filter.clear,
                        child: Text(l10n.settingsSearchClear),
                      ),
                    ],
                  ],
                ),
              );
            }
            final groupIndex = index - topItemCount;
            final (scope, defs) = groups[groupIndex];
            final (scopeIcon, scopeTone) = _scopeIcon(scope);
            return Padding(
              padding: EdgeInsets.only(top: groupIndex > 0 ? t.space24 : 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      EnjoyIconTile(icon: scopeIcon, tone: scopeTone, size: 26),
                      const SizedBox(width: 10),
                      Text(
                        hotkeysScopeLabel(l10n, scope),
                        style: tt.titleMedium?.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: t.ink,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '${defs.length}',
                        style: enjoyMonoStyle(
                          context,
                          size: 12,
                          weight: FontWeight.w500,
                          color: t.ink3,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: t.space12),
                  EnjoyCard(
                    padding: EdgeInsets.zero,
                    clip: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < defs.length; i++) ...[
                          if (i > 0)
                            const SettingsRowDivider(insetForLeading: false),
                          _HotkeyEditRow(
                            description: hotkeyDescription(l10n, defs[i]),
                            customized: ctrl.hasCustomBinding(defs[i].id),
                            customizedLabel: l10n.hotkeysCustomizedBadge,
                            binding: ctrl.effectiveKeys(defs[i].id),
                            editTooltip: l10n.hotkeysEditTooltip,
                            resetTooltip: l10n.hotkeysResetTooltip,
                            onEdit: () => editBinding(defs[i]),
                            onReset: ctrl.hasCustomBinding(defs[i].id)
                                ? () => ctrl.resetBinding(defs[i].id)
                                : null,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// Edge of the trailing edit / reset action buttons in a hotkey row on desktop.
const double kHotkeyRowActionSize = 36;

/// Edge of the trailing edit / reset action buttons on compact touch widths.
const double kHotkeyRowActionSizeTouch = 44;

class _HotkeyEditRow extends StatelessWidget {
  const _HotkeyEditRow({
    required this.description,
    required this.customized,
    required this.customizedLabel,
    required this.binding,
    required this.editTooltip,
    required this.resetTooltip,
    required this.onEdit,
    required this.onReset,
  });

  final String description;
  final bool customized;
  final String customizedLabel;
  final String binding;
  final String editTooltip;
  final String resetTooltip;
  final VoidCallback onEdit;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final compact = MediaQuery.sizeOf(context).width < t.breakpointCompact;
    final actionSize = compact
        ? kHotkeyRowActionSizeTouch
        : kHotkeyRowActionSize;

    final content = HotkeyRowContent(
      description: description,
      customized: customized,
      customizedLabel: customizedLabel,
    );
    final editButton = EnjoyIconButton(
      icon: EnjoyIcons.edit,
      variant: EnjoyButtonVariant.ghost,
      onPressed: onEdit,
      tooltip: editTooltip,
      size: actionSize,
    );
    final resetButton = EnjoyIconButton(
      icon: EnjoyIcons.refresh,
      variant: EnjoyButtonVariant.ghost,
      onPressed: onReset,
      tooltip: resetTooltip,
      size: actionSize,
    );

    return EnjoyPressable(
      onTap: onEdit,
      borderRadius: BorderRadius.circular(t.radiusMd),
      pressedScale: kSettingsRowPressedScale,
      child: Padding(
        padding: EdgeInsets.symmetric(
          vertical: compact ? t.space12 : t.space8,
          horizontal: t.space16,
        ),
        child: compact
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  content,
                  SizedBox(height: t.space8),
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: KbdChordRow(binding: binding, compact: true),
                        ),
                      ),
                      SizedBox(width: t.space8),
                      editButton,
                      SizedBox(width: t.space4),
                      resetButton,
                    ],
                  ),
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: content),
                  SizedBox(width: t.space12),
                  KbdChordRow(binding: binding, compact: true),
                  SizedBox(width: t.space8),
                  editButton,
                  SizedBox(width: t.space4),
                  resetButton,
                ],
              ),
      ),
    );
  }
}
