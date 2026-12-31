/// Expandable card for lookup sheet sections (lazy body until first expand).
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class LookupExpansionCard extends StatefulWidget {
  const LookupExpansionCard({
    required this.title,
    required this.initiallyExpanded,
    required this.bodyBuilder,
    this.leading,
    this.headerTrailingBuilder,
    super.key,
  });

  final String title;
  final bool initiallyExpanded;
  final Widget? leading;

  /// Optional header action (e.g. Refresh) built beside the chevron only while
  /// expanded and after the section has started loading.
  final WidgetBuilder? headerTrailingBuilder;

  /// Built only after the section is expanded for the first time.
  final Widget Function(BuildContext context) bodyBuilder;

  @override
  State<LookupExpansionCard> createState() => _LookupExpansionCardState();
}

class _LookupExpansionCardState extends State<LookupExpansionCard> {
  late bool _expanded = widget.initiallyExpanded;
  late bool _shouldLoad = widget.initiallyExpanded;

  void _toggle() {
    setState(() {
      _expanded = !_expanded;
      if (_expanded) _shouldLoad = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final showTrailing =
        _expanded && _shouldLoad && widget.headerTrailingBuilder != null;

    final chevron = AnimatedRotation(
      turns: _expanded ? 0.5 : 0,
      duration: t.motionFast,
      curve: Curves.easeOutCubic,
      child: Icon(EnjoyIcons.chevronDown, color: t.ink3, size: 18),
    );

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: t.paper,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(t.radiusTile),
          side: BorderSide(color: t.line),
        ),
      ),
      child: ClipRSuperellipse(
        borderRadius: BorderRadius.circular(t.radiusTile),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    expanded: _expanded,
                    button: true,
                    label: widget.title,
                    child: EnjoyPressable(
                      borderRadius: BorderRadius.circular(t.radiusSm),
                      onTap: _toggle,
                      child: Padding(
                        padding: EdgeInsetsDirectional.fromSTEB(
                          t.space12 + 2,
                          t.space12,
                          showTrailing ? t.space4 : t.space12,
                          t.space12,
                        ),
                        child: Row(
                          children: [
                            if (widget.leading != null) ...[
                              IconTheme(
                                data: IconThemeData(color: t.ink2, size: 17),
                                child: widget.leading!,
                              ),
                              SizedBox(width: t.space8),
                            ],
                            Expanded(
                              child: Text(
                                widget.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: tt.titleSmall?.copyWith(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: t.ink,
                                ),
                              ),
                            ),
                            if (!_expanded && !_shouldLoad) ...[
                              SizedBox(width: t.space8),
                              Text(
                                l10n.lookupTapToExpand,
                                style: tt.bodySmall?.copyWith(
                                  fontSize: 12,
                                  color: t.ink3,
                                ),
                              ),
                            ],
                            if (!showTrailing) ...[
                              SizedBox(width: t.space8),
                              chevron,
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (showTrailing) ...[
                  widget.headerTrailingBuilder!(context),
                  EnjoyPressable(
                    borderRadius: BorderRadius.circular(t.radiusSm),
                    onTap: _toggle,
                    semanticsLabel: widget.title,
                    child: Padding(
                      padding: EdgeInsetsDirectional.fromSTEB(
                        t.space4,
                        t.space12,
                        t.space12,
                        t.space12,
                      ),
                      child: chevron,
                    ),
                  ),
                ],
              ],
            ),
            AnimatedSize(
              duration: t.motionStandard,
              curve: Curves.easeInOutCubic,
              alignment: Alignment.topCenter,
              child: _expanded
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Divider(height: 1, color: t.line),
                        Padding(
                          padding: EdgeInsets.all(t.space12 + 2),
                          child: AnimatedSwitcher(
                            duration: t.motionFast,
                            layoutBuilder: (current, previous) => Stack(
                              alignment: AlignmentDirectional.topStart,
                              children: [...previous, ?current],
                            ),
                            child: _shouldLoad
                                ? KeyedSubtree(
                                    key: const ValueKey<String>('body'),
                                    child: widget.bodyBuilder(context),
                                  )
                                : KeyedSubtree(
                                    key: const ValueKey<String>('hint'),
                                    child: Align(
                                      alignment:
                                          AlignmentDirectional.centerStart,
                                      child: Text(
                                        l10n.lookupTapToExpand,
                                        style: tt.bodySmall?.copyWith(
                                          color: t.ink3,
                                        ),
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}
