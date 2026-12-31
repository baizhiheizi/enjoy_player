/// Radio-style selectable rows used inside the subtitle track lists.
///
/// Compact single-line layout: leading radio + title (Expanded) + provider and
/// language chips + trailing delete. Unselected rows are borderless with a
/// 1px bottom divider; selected rows get a tinted card.
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_selection_controls.dart';
import 'package:enjoy_player/features/transcript/domain/transcript_track.dart';
import 'package:enjoy_player/features/transcript/presentation/subtitle_track_picker_helpers.dart';
import 'package:enjoy_player/features/transcript/presentation/subtitle_track_picker_primitives.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class _CompactOptionRow<T> extends StatelessWidget {
  const _CompactOptionRow({
    required this.value,
    required this.selected,
    required this.title,
    required this.padding,
    required this.chips,
    this.enabled = true,
    this.onTap,
    this.deleteLabel,
    this.onDelete,
  });

  final T value;
  final bool selected;
  final String title;
  final EdgeInsetsGeometry padding;
  final List<Widget> chips;
  final bool enabled;
  final VoidCallback? onTap;
  final String? deleteLabel;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final compact = MediaQuery.sizeOf(context).width < t.breakpointCompact;
    final rowHeight = compact ? 48.0 : 40.0;
    final radius = BorderRadius.circular(t.radiusControl);
    final titleColor = !enabled
        ? t.ink3
        : selected
        ? t.originalInk
        : t.ink;

    final row = Padding(
      padding: EdgeInsetsDirectional.only(
        start: 10,
        end: onDelete != null ? 4 : 10,
      ),
      child: Row(
        children: [
          EnjoyRadioDot(selected: selected, enabled: enabled),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tt.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
                letterSpacing: enjoyLetterSpacing(context, -0.1),
                height: 1.2,
                color: titleColor,
              ),
            ),
          ),
          if (chips.isNotEmpty) ...[
            const SizedBox(width: 8),
            ..._spaced(chips, const SizedBox(width: 6)),
          ],
          if (onDelete != null) ...[
            SizedBox(width: compact ? 8 : 6),
            EnjoyIconButton(
              icon: EnjoyIcons.delete,
              tooltip: deleteLabel!,
              variant: EnjoyButtonVariant.ghost,
              size: compact ? 44 : 36,
              onPressed: onDelete,
            ),
          ],
        ],
      ),
    );

    final tappable = EnjoyPressable(
      onTap: !enabled
          ? null
          : onTap ??
                () => RadioGroup.maybeOf<T>(context)?.onChanged.call(value),
      borderRadius: radius,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: rowHeight),
        child: row,
      ),
    );

    return Padding(
      padding: padding,
      child: selected
          ? DecoratedBox(
              decoration: ShapeDecoration(
                color: t.originalSoft,
                shape: RoundedSuperellipseBorder(
                  borderRadius: radius,
                  side: BorderSide(color: t.originalLine),
                ),
              ),
              child: ClipRSuperellipse(borderRadius: radius, child: tappable),
            )
          : DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: t.line.withValues(alpha: 0.7)),
                ),
              ),
              child: tappable,
            ),
    );
  }

  static List<Widget> _spaced(List<Widget> children, Widget gap) {
    final out = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) out.add(gap);
      out.add(children[i]);
    }
    return out;
  }
}

class TrackOptionTile<T> extends StatelessWidget {
  const TrackOptionTile({
    super.key,
    required this.value,
    required this.selected,
    required this.track,
    required this.padding,
    required this.onDelete,
  });

  final T value;
  final bool selected;
  final TranscriptTrack track;
  final EdgeInsetsGeometry padding;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final label = trackLabel(track);
    final badgeColors = providerBadgeColors(cs, track.source);

    final chips = <Widget>[
      MetaChip(
        label: providerLabel(l10n, track.source),
        background: badgeColors.bg,
        foreground: badgeColors.fg,
      ),
      if (track.language.isNotEmpty && track.language != 'und')
        MetaChip(
          label: track.language.toUpperCase(),
          background: t.sunk,
          foreground: t.ink2,
        ),
    ];

    return _CompactOptionRow<T>(
      value: value,
      selected: selected,
      title: label,
      padding: padding,
      chips: chips,
      deleteLabel: l10n.subtitlesDeleteTrack,
      onDelete: onDelete,
    );
  }
}

class AutoTranslateOptionTile extends StatelessWidget {
  const AutoTranslateOptionTile({
    super.key,
    required this.value,
    required this.selected,
    required this.padding,
    required this.targetLanguage,
    this.enabled = true,
  });

  final String value;
  final bool selected;
  final EdgeInsetsGeometry padding;
  final String targetLanguage;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final badgeColors = providerBadgeColors(cs, 'ai');

    final chips = <Widget>[
      MetaChip(
        label: providerLabel(l10n, 'ai'),
        background: badgeColors.bg,
        foreground: badgeColors.fg,
      ),
      if (targetLanguage.isNotEmpty)
        MetaChip(
          label: l10n.subtitlesAutoTranslateLanguageChip(
            targetLanguage.toUpperCase(),
          ),
          background: t.sunk,
          foreground: t.ink2,
        ),
    ];

    return _CompactOptionRow<String?>(
      value: value,
      selected: selected,
      title: l10n.subtitlesAutoTranslate,
      padding: padding,
      chips: chips,
      enabled: enabled,
    );
  }
}

class NoneOptionTile extends StatelessWidget {
  const NoneOptionTile({
    super.key,
    required this.padding,
    required this.label,
    required this.selected,
  });

  final EdgeInsetsGeometry padding;
  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return _CompactOptionRow<String?>(
      value: null,
      selected: selected,
      title: label,
      padding: padding,
      chips: const [],
    );
  }
}
