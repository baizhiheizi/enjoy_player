/// Read-only list of shortcuts (web `HotkeysHelpModal` parity) — cheatsheet.
library;

import 'dart:async';

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/settings_search_input.dart';
import 'package:enjoy_player/features/hotkeys/application/hotkeys_cheatsheet_open.dart';
import 'package:enjoy_player/features/hotkeys/application/hotkeys_ctrl.dart';
import 'package:enjoy_player/features/hotkeys/domain/hotkey_definitions.dart';
import 'package:enjoy_player/features/hotkeys/presentation/hotkey_format.dart';
import 'package:enjoy_player/features/hotkeys/presentation/hotkeys_description.dart';
import 'package:enjoy_player/features/hotkeys/presentation/hotkeys_filter.dart';
import 'package:enjoy_player/features/hotkeys/presentation/widgets/hotkey_row.dart';
import 'package:enjoy_player/features/hotkeys/presentation/widgets/kbd_chip.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Width at which the cheatsheet switches from one to two columns.
const double _kHotkeysHelpTwoColumnMinWidth = 620;

class HotkeysHelpDialog extends ConsumerStatefulWidget {
  const HotkeysHelpDialog({super.key});

  @override
  ConsumerState<HotkeysHelpDialog> createState() => _HotkeysHelpDialogState();
}

class _HotkeysHelpDialogState extends ConsumerState<HotkeysHelpDialog> {
  final _search = TextEditingController();
  final _focus = FocusNode(debugLabel: 'hotkeys-help');

  @override
  void dispose() {
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;

    ref.watch(hotkeysCtrlProvider);
    final ctrl = ref.read(hotkeysCtrlProvider.notifier);
    final helpKeyLabel = formatHotkeyForDisplay(
      ctrl.effectiveKeys('global.help'),
    );

    return Dialog(
      child: Focus(
        focusNode: _focus,
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent &&
              event.logicalKey == LogicalKeyboardKey.escape) {
            Navigator.of(context).pop();
            hotkeysCheatsheetOpen.value = false;
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: t.transcriptMaxListen,
            maxHeight: MediaQuery.sizeOf(context).height * 0.85,
          ),
          child: Padding(
            padding: EdgeInsets.all(t.space24),
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: _search,
              builder: (context, value, _) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.hotkeysTitle,
                            style: tt.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: t.ink,
                            ),
                          ),
                        ),
                        EnjoyIconButton(
                          icon: EnjoyIcons.close,
                          variant: EnjoyButtonVariant.ghost,
                          size:
                              MediaQuery.sizeOf(context).width <
                                  t.breakpointCompact
                              ? t.iconButtonSizePhone
                              : 36,
                          tooltip: MaterialLocalizations.of(context)
                              .closeButtonLabel,
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    SizedBox(height: t.space12),
                    SettingsSearchInput(
                      controller: _search,
                      hint: l10n.hotkeysHelpSearchHint,
                      clearTooltip: l10n.settingsSearchClear,
                      hasQuery: value.text.isNotEmpty,
                      onChanged: (_) {},
                      onClear: _search.clear,
                    ),
                    SizedBox(height: t.space16),
                    Expanded(
                      child: _HotkeysHelpList(
                        query: value.text,
                        ctrl: ctrl,
                        l10n: l10n,
                      ),
                    ),
                    SizedBox(height: t.space12),
                    Divider(height: 1, thickness: 1, color: t.line),
                    SizedBox(height: t.space12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            l10n.hotkeysHintFooter(helpKeyLabel),
                            style: tt.bodySmall?.copyWith(
                              color: t.ink3,
                              height: 1.35,
                            ),
                          ),
                        ),
                        SizedBox(width: t.space12),
                        EnjoyButton.ghost(
                          size: EnjoyButtonSize.small,
                          onPressed: () {
                            final router = GoRouter.of(context);
                            Navigator.of(context).pop();
                            unawaited(router.push('/settings/keyboard'));
                          },
                          child: Text(
                            l10n.hotkeysHelpCustomize,
                            style: TextStyle(color: t.brandInk),
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _HotkeysHelpList extends StatelessWidget {
  const _HotkeysHelpList({
    required this.query,
    required this.ctrl,
    required this.l10n,
  });

  final String query;
  final HotkeysCtrl ctrl;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final listWidth = constraints.maxWidth.clamp(0.0, double.infinity);
        final twoCol = listWidth >= _kHotkeysHelpTwoColumnMinWidth;
        final gap = t.space24;
        final colWidth = twoCol ? (listWidth - gap) / 2 : listWidth;

        final groups = hotkeyScopeGroups(
          hotkeyDefinitions,
          query: query,
          l10n: l10n,
          effectiveKeys: ctrl.effectiveKeys,
        );

        if (groups.isEmpty) {
          return Center(
            child: Text(
              l10n.hotkeysHelpEmpty,
              style: tt.bodyMedium?.copyWith(color: t.ink3),
            ),
          );
        }

        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, (scope, defs)) in groups.indexed) ...[
                Padding(
                  padding: EdgeInsets.only(
                    top: index == 0 ? 0 : t.space20,
                    bottom: t.space8,
                  ),
                  child: EnjoyOverline(hotkeysScopeLabel(l10n, scope)),
                ),
                Wrap(
                  spacing: gap,
                  runSpacing: 0,
                  children: [
                    for (final def in defs)
                      SizedBox(
                        width: colWidth,
                        child: _HotkeyHelpRow(
                          description: hotkeyDescription(l10n, def),
                          customized: ctrl.hasCustomBinding(def.id),
                          customizedLabel: l10n.hotkeysCustomizedBadge,
                          binding: ctrl.effectiveKeys(def.id),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _HotkeyHelpRow extends StatelessWidget {
  const _HotkeyHelpRow({
    required this.description,
    required this.customized,
    required this.customizedLabel,
    required this.binding,
  });

  final String description;
  final bool customized;
  final String customizedLabel;
  final String binding;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.line)),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: t.space8),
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
          ],
        ),
      ),
    );
  }
}

/// Opens the cheatsheet and keeps [hotkeysCheatsheetOpen] in sync for `?` toggle.
Future<void> showHotkeysHelpDialog(BuildContext context) {
  hotkeysCheatsheetOpen.value = true;
  return showEnjoyDialog<void>(
    context: context,
    builder: (ctx) => const HotkeysHelpDialog(),
  ).whenComplete(() {
    hotkeysCheatsheetOpen.value = false;
  });
}
