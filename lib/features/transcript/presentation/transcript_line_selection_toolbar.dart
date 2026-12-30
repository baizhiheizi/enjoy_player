/// Selection-aware rich text with custom Look Up / Copy toolbar using
/// [SelectionArea] and [Text.rich] instead of per-cue [SelectableText].
library;

import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/features/hotkeys/presentation/hotkey_focus_policy.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_text_selection_scope.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

String? _trimLookupSlice(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  if (trimmed.isEmpty || trimmed.length > 100) return null;
  return trimmed;
}

class TranscriptSelectableRichText extends StatelessWidget {
  const TranscriptSelectableRichText({
    required this.span,
    this.onTap,
    this.onLookupRequested,
    super.key,
  });

  final TextSpan span;
  final VoidCallback? onTap;
  final ValueChanged<String>? onLookupRequested;

  @override
  Widget build(BuildContext context) {
    return TranscriptWordSelectionArea(
      onTap: onTap,
      onLookupRequested: onLookupRequested,
      child: Text.rich(span),
    );
  }
}

class TranscriptWordSelectionArea extends StatefulWidget {
  const TranscriptWordSelectionArea({
    required this.child,
    this.onTap,
    this.onLookupRequested,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final ValueChanged<String>? onLookupRequested;

  @override
  State<TranscriptWordSelectionArea> createState() =>
      _TranscriptWordSelectionAreaState();
}

class _TranscriptWordSelectionAreaState
    extends State<TranscriptWordSelectionArea> {
  final GlobalKey<SelectionAreaState> _areaKey =
      GlobalKey<SelectionAreaState>();
  final ValueNotifier<bool> _toolbarAllowed = ValueNotifier<bool>(false);
  Timer? _selectionToolbarTimer;
  OverlayEntry? _fallbackToolbarEntry;
  String? _selectedPlainText;
  Offset? _lastPointerDownPosition;
  DateTime? _lastPointerDownAt;
  Offset? _lastPointerUpPosition;
  bool _pointerDown = false;
  bool _contextMenuActive = false;
  bool _selectionChangedDuringPointer = false;

  static const _toolbarDebounce = Duration(milliseconds: 200);

  @override
  void dispose() {
    _selectionToolbarTimer?.cancel();
    _removeFallbackToolbar();
    _toolbarAllowed.dispose();
    super.dispose();
  }

  SelectableRegionState? get _regionState =>
      _areaKey.currentState?.selectableRegion;

  void _removeFallbackToolbar() {
    _fallbackToolbarEntry?.remove();
    _fallbackToolbarEntry = null;
  }

  void _dismissToolbars() {
    _selectionToolbarTimer?.cancel();
    _selectionToolbarTimer = null;
    _toolbarAllowed.value = false;
    _removeFallbackToolbar();
  }

  void _showFallbackToolbar() {
    if (!mounted || _pointerDown || _contextMenuActive) return;
    final selected = _selectedPlainText;
    if (selected == null || selected.isEmpty) return;
    final region = _regionState;
    if (region == null || !region.mounted) return;
    final l10n = AppLocalizations.of(context);
    if (l10n == null) return;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    final box = context.findRenderObject() as RenderBox?;
    final anchor =
        _lastPointerUpPosition ??
        (box != null && box.hasSize
            ? box.localToGlobal(box.size.topCenter(Offset.zero))
            : Offset.zero);
    _removeFallbackToolbar();
    final entry = OverlayEntry(
      builder: (menuContext) => AdaptiveTextSelectionToolbar.buttonItems(
        anchors: TextSelectionToolbarAnchors(primaryAnchor: anchor),
        buttonItems: _menuItems(
          menuContext: menuContext,
          selectableRegionState: region,
          l10n: l10n,
        ),
      ),
    );
    _fallbackToolbarEntry = entry;
    overlay.insert(entry);
  }

  bool get _isDesktopSelectionPlatform => switch (defaultTargetPlatform) {
    TargetPlatform.macOS ||
    TargetPlatform.linux ||
    TargetPlatform.windows => true,
    _ => false,
  };

  void _scheduleToolbarShow() {
    _selectionToolbarTimer?.cancel();
    _selectionToolbarTimer = Timer(_toolbarDebounce, () {
      _selectionToolbarTimer = null;
      if (!mounted || _pointerDown) return;
      final selected = _selectedPlainText;
      if (selected == null || selected.isEmpty) return;
      _toolbarAllowed.value = true;
      if (_isDesktopSelectionPlatform && !_contextMenuActive) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _pointerDown || _contextMenuActive) return;
          _showFallbackToolbar();
        });
      }
    });
  }

  void _onSelectionChanged(String? plainText) {
    _selectedPlainText = plainText;
    if (_pointerDown) {
      _selectionChangedDuringPointer = true;
    }
    _dismissToolbars();
    if (plainText == null || plainText.isEmpty) return;
    if (_pointerDown) return;
    _scheduleToolbarShow();
  }

  void _onPointerDown(PointerDownEvent event) {
    _pointerDown = true;
    _lastPointerDownPosition = event.position;
    _lastPointerDownAt = DateTime.now();
    _selectionChangedDuringPointer = false;
    _contextMenuActive = false;
    _dismissToolbars();
  }

  void _onPointerUp(PointerUpEvent event) {
    _pointerDown = false;
    _lastPointerUpPosition = event.position;
    final selected = _selectedPlainText;
    if (selected != null && selected.isNotEmpty) {
      _scheduleToolbarShow();
      return;
    }
    final downPos = _lastPointerDownPosition;
    final downAt = _lastPointerDownAt;
    if (!_selectionChangedDuringPointer &&
        downPos != null &&
        downAt != null &&
        (event.position - downPos).distance < 18.0 &&
        DateTime.now().difference(downAt) < const Duration(milliseconds: 300)) {
      widget.onTap?.call();
    }
  }

  void _onPointerCancel() {
    _pointerDown = false;
    final selected = _selectedPlainText;
    if (selected != null && selected.isNotEmpty) {
      _scheduleToolbarShow();
    }
  }

  List<ContextMenuButtonItem> _menuItems({
    required BuildContext menuContext,
    required SelectableRegionState selectableRegionState,
    required AppLocalizations l10n,
  }) {
    final items = <ContextMenuButtonItem>[];
    final lookupText = widget.onLookupRequested == null
        ? null
        : _trimLookupSlice(_selectedPlainText);
    if (lookupText != null) {
      items.add(
        ContextMenuButtonItem(
          label: l10n.lookupSheetTitle,
          onPressed: () {
            Haptics.selection(menuContext);
            _dismissToolbars();
            selectableRegionState.hideToolbar();
            releasePrimaryFocusForGlobalHotkeys();
            widget.onLookupRequested!(lookupText);
          },
        ),
      );
    }
    items.add(
      ContextMenuButtonItem(
        type: ContextMenuButtonType.copy,
        label: l10n.lookupCopy,
        onPressed: () async {
          Haptics.selection(menuContext);
          final raw = _selectedPlainText;
          if (raw != null && raw.isNotEmpty) {
            await Clipboard.setData(ClipboardData(text: raw));
          } else {
            for (final item in selectableRegionState.contextMenuButtonItems) {
              if (item.type == ContextMenuButtonType.copy) {
                item.onPressed?.call();
                break;
              }
            }
          }
          _dismissToolbars();
          selectableRegionState.hideToolbar();
          if (menuContext.mounted) {
            AppNotice.success(menuContext, l10n.lookupCopySuccess);
          }
        },
      ),
    );
    items.add(
      ContextMenuButtonItem(
        type: ContextMenuButtonType.selectAll,
        onPressed: () {
          Haptics.selection(menuContext);
          _removeFallbackToolbar();
          selectableRegionState.selectAll(SelectionChangedCause.toolbar);
        },
      ),
    );
    return items;
  }

  Widget _toolbarBuilder(
    BuildContext menuContext,
    SelectableRegionState selectableRegionState,
  ) {
    _contextMenuActive = true;
    if (_fallbackToolbarEntry != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _removeFallbackToolbar();
      });
    }
    return ValueListenableBuilder<bool>(
      valueListenable: _toolbarAllowed,
      builder: (context, allowed, _) {
        if (!allowed) return const SizedBox.shrink();
        final l10n = AppLocalizations.of(menuContext);
        if (l10n == null) {
          return AdaptiveTextSelectionToolbar.selectableRegion(
            selectableRegionState: selectableRegionState,
          );
        }
        return AdaptiveTextSelectionToolbar.buttonItems(
          anchors: selectableRegionState.contextMenuAnchors,
          buttonItems: _menuItems(
            menuContext: menuContext,
            selectableRegionState: selectableRegionState,
            l10n: l10n,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return TranscriptTextSelectionScope(
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _onPointerDown,
        onPointerUp: _onPointerUp,
        onPointerCancel: (_) => _onPointerCancel(),
        child: SelectionArea(
          key: _areaKey,
          onSelectionChanged: (selected) {
            _onSelectionChanged(selected?.plainText);
          },
          contextMenuBuilder: _toolbarBuilder,
          child: widget.child,
        ),
      ),
    );
  }
}
