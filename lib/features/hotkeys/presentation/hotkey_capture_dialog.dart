/// Dialog to capture one key chord for shortcut customization.
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/features/hotkeys/application/hotkeys_ctrl.dart';
import 'package:enjoy_player/features/hotkeys/domain/hotkey_chord.dart';
import 'package:enjoy_player/features/hotkeys/presentation/widgets/kbd_chip.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// True while [HotkeyCaptureDialog] is mounted so global hotkeys never hijack
/// chords being rebound.
final ValueNotifier<bool> hotkeyCaptureActive = ValueNotifier<bool>(false);

class HotkeyCaptureDialog extends StatefulWidget {
  const HotkeyCaptureDialog({
    this.actionLabel,
    this.currentBinding,
    this.conflictLabelFor,
    super.key,
  });

  final String? actionLabel;
  final String? currentBinding;
  final String? Function(String chord)? conflictLabelFor;

  @override
  State<HotkeyCaptureDialog> createState() => _HotkeyCaptureDialogState();
}

class _HotkeyCaptureDialogState extends State<HotkeyCaptureDialog> {
  final FocusNode _focus = FocusNode(debugLabel: 'hotkey-capture');
  String? _lastChordAttempt;
  String? _conflictAction;

  @override
  void initState() {
    super.initState();
    hotkeyCaptureActive.value = true;
  }

  @override
  void dispose() {
    hotkeyCaptureActive.value = false;
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      Navigator.of(context).pop<String>(null);
      return KeyEventResult.handled;
    }
    final serialized = serializeChordFromKeyEvent(event);
    if (serialized != null) {
      if (isValidHotkeyBindingString(serialized)) {
        final conflict = widget.conflictLabelFor?.call(serialized);
        if (conflict != null) {
          setState(() {
            _lastChordAttempt = serialized;
            _conflictAction = conflict;
          });
          return KeyEventResult.handled;
        }
        setState(() {
          _lastChordAttempt = serialized;
          _conflictAction = null;
        });
        Navigator.of(context).pop<String>(serialized);
        return KeyEventResult.handled;
      }
      setState(() {
        _lastChordAttempt = serialized;
        _conflictAction = null;
      });
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final actionLabel = widget.actionLabel;
    final currentBinding = widget.currentBinding;
    final hasConflict = _conflictAction != null;

    return AlertDialog(
      title: actionLabel != null && actionLabel.isNotEmpty
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                EnjoyOverline(l10n.hotkeysCaptureTitle),
                SizedBox(height: t.space4),
                Text(
                  actionLabel,
                  style: tt.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: t.ink,
                  ),
                ),
              ],
            )
          : Text(l10n.hotkeysCaptureTitle),
      content: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: t.modalMaxWidth),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (currentBinding != null && currentBinding.isNotEmpty) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.hotkeysCaptureCurrentLabel,
                      style: tt.bodySmall?.copyWith(color: t.ink3),
                    ),
                  ),
                  SizedBox(width: t.space12),
                  KbdChordRow(binding: currentBinding, compact: true),
                ],
              ),
              SizedBox(height: t.space12),
            ],
            Focus(
              autofocus: true,
              focusNode: _focus,
              onKeyEvent: _onKey,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: t.ground,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(t.radiusTile),
                    side: BorderSide(
                      color: hasConflict ? t.danger : t.line,
                      width: hasConflict ? 1.5 : 1,
                    ),
                  ),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 72),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: t.space16,
                      vertical: t.space16,
                    ),
                    child: Center(
                      child: _lastChordAttempt != null
                          ? Semantics(
                              label: _lastChordAttempt,
                              child: KbdChordRow(binding: _lastChordAttempt!),
                            )
                          : Text(
                              l10n.hotkeysCaptureHint,
                              textAlign: TextAlign.center,
                              style: tt.bodyMedium?.copyWith(color: t.ink2),
                            ),
                    ),
                  ),
                ),
              ),
            ),
            if (hasConflict) ...[
              SizedBox(height: t.space12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Icon(EnjoyIcons.error, size: 16, color: t.danger),
                  SizedBox(width: t.space8),
                  Expanded(
                    child: Text(
                      l10n.hotkeysCaptureConflictNamed(_conflictAction!),
                      style: tt.bodySmall?.copyWith(
                        color: t.danger,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      actions: [
        EnjoyButton.secondary(
          onPressed: () => Navigator.of(context).pop<String>(null),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
      ],
    );
  }
}
