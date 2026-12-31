/// Shared loading affordance for transcript manual actions.
library;

import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_option_row.dart';
import 'package:material_ui/material_ui.dart';

/// Primary or secondary Duet action button with inline loading spinner.
class TranscriptBusyButton extends StatefulWidget {
  const TranscriptBusyButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.filled = false,
    super.key,
  });

  final IconData icon;
  final String label;
  final Future<void> Function() onPressed;
  final bool filled;

  @override
  State<TranscriptBusyButton> createState() => _TranscriptBusyButtonState();
}

class _TranscriptBusyButtonState extends State<TranscriptBusyButton> {
  bool _busy = false;

  Future<void> _run() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onPressed();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final child = _busy
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Builder(
                builder: (ctx) => LoadingIcon(
                  size: 16,
                  strokeWidth: 2,
                  color: IconTheme.of(ctx).color ?? t.ink2,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(child: Text(widget.label)),
            ],
          )
        : Text(widget.label);

    if (widget.filled) {
      return EnjoyButton.primary(
        onPressed: _busy ? null : _run,
        icon: _busy ? null : widget.icon,
        expand: true,
        child: child,
      );
    }
    return EnjoyButton.secondary(
      onPressed: _busy ? null : _run,
      icon: _busy ? null : widget.icon,
      expand: true,
      child: child,
    );
  }
}

/// Duet option row with a busy leading icon for picker actions.
class TranscriptBusyListTile extends StatefulWidget {
  const TranscriptBusyListTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.busy,
    this.tapWhenBusy = false,
    this.contentPadding,
    this.progress,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Future<void> Function() onTap;

  /// When non-null, the spinner follows this flag instead of a local future.
  final bool? busy;

  /// When true, [onTap] stays enabled while busy (cancel / retry).
  final bool tapWhenBusy;
  final EdgeInsetsGeometry? contentPadding;

  /// Determinate `0…1` while [busy]. Null keeps an indeterminate spinner.
  final double? progress;

  @override
  State<TranscriptBusyListTile> createState() => _TranscriptBusyListTileState();
}

class _TranscriptBusyListTileState extends State<TranscriptBusyListTile> {
  bool _busy = false;

  Future<void> _run() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onTap();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final showBusy = widget.busy ?? _busy;
    final usesExternalBusy = widget.busy != null;
    final tapEnabled = widget.tapWhenBusy || !showBusy;
    final progress = showBusy ? widget.progress : null;
    final row = EnjoyOptionRow(
      title: widget.title,
      subtitle: widget.subtitle,
      padding:
          widget.contentPadding ??
          const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      leading: showBusy
          ? LoadingIcon(size: 19, color: t.originalInk, value: progress)
          : Icon(widget.icon, size: 19, color: t.ink2),
      enabled: tapEnabled,
      onTap: !tapEnabled
          ? null
          : usesExternalBusy
          ? () => widget.onTap()
          : _run,
    );
    if (progress == null) return row;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        row,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(1),
            child: SizedBox(
              height: 2,
              child: DecoratedBox(
                decoration: BoxDecoration(color: t.sunk),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FractionallySizedBox(
                    widthFactor: progress.clamp(0.0, 1.0),
                    child: ColoredBox(color: t.original),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
