/// Settings rows for customizing shortcuts (Drift-backed via [HotkeysCtrl]).
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/features/hotkeys/application/hotkeys_ctrl.dart';
import 'package:enjoy_player/features/hotkeys/domain/hotkey_definitions.dart';
import 'package:enjoy_player/features/hotkeys/presentation/hotkey_capture_dialog.dart';
import 'package:enjoy_player/features/hotkeys/presentation/hotkeys_description.dart';
import 'package:enjoy_player/features/hotkeys/presentation/hotkeys_filter.dart';
import 'package:enjoy_player/features/hotkeys/presentation/widgets/hotkey_row.dart';
import 'package:enjoy_player/features/hotkeys/presentation/widgets/kbd_chip.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/settings_row.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/settings_search_field.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    ref.watch(hotkeysCtrlProvider);
    final ctrl = ref.read(hotkeysCtrlProvider.notifier);

    Future<void> editBinding(String id) async {
      final chord = await showEnjoyDialog<String>(
        context: context,
        builder: (ctx) => const HotkeyCaptureDialog(),
      );
      if (chord == null || !context.mounted) return;
      final ok = await ctrl.setBinding(id, chord);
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
                child: Center(
                  child: Text(
                    l10n.hotkeysHelpEmpty,
                    style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ),
              );
            }
            final groupIndex = index - topItemCount;
            final (scope, defs) = groups[groupIndex];
            return Padding(
              padding: EdgeInsets.only(top: groupIndex > 0 ? t.space24 : 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: ShapeDecoration(
                          color: t.sunk,
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: Text(
                          hotkeysScopeLabel(
                            l10n,
                            scope,
                          ).characters.first.toUpperCase(),
                          style: enjoyMonoStyle(
                            context,
                            size: 11,
                            weight: FontWeight.w600,
                            color: t.ink2,
                          ),
                        ),
                      ),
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
                            onEdit: () => editBinding(defs[i].id),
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

/// Edge of the trailing edit / reset action buttons in a hotkey row.
const double kHotkeyRowActionSize = 30;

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

    return EnjoyPressable(
      onTap: onEdit,
      borderRadius: BorderRadius.circular(t.radiusMd),
      pressedScale: kSettingsRowPressedScale,
      child: Padding(
        padding: EdgeInsets.symmetric(
          vertical: t.space8,
          horizontal: t.space12,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: HotkeyRowContent(
                description: description,
                customized: customized,
                customizedLabel: customizedLabel,
              ),
            ),
            SizedBox(width: t.space12),
            KbdChordRow(binding: binding, compact: true),
            SizedBox(width: t.space8),
            EnjoyIconButton(
              icon: EnjoyIcons.edit,
              onPressed: onEdit,
              tooltip: editTooltip,
              size: kHotkeyRowActionSize,
            ),
            SizedBox(width: t.space8),
            EnjoyIconButton(
              icon: EnjoyIcons.refresh,
              onPressed: onReset,
              tooltip: resetTooltip,
              size: kHotkeyRowActionSize,
            ),
          ],
        ),
      ),
    );
  }
}
