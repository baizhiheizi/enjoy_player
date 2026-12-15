part of 'rewrite_stage.dart';

class _NativeTextCard extends StatelessWidget {
  const _NativeTextCard({
    required this.controller,
    required this.focusNode,
    required this.l10n,
    required this.theme,
    required this.enabled,
    required this.showReTranslate,
    required this.isRetranslating,
    required this.onChanged,
    required this.onReTranslate,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final AppLocalizations l10n;
  final ThemeData theme;
  final bool enabled;
  final bool showReTranslate;
  final bool isRetranslating;
  final ValueChanged<String> onChanged;
  final VoidCallback? onReTranslate;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final scheme = theme.colorScheme;

    return EnjoyCard(
      elevated: false,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              t.space16,
              t.space16,
              t.space12,
              t.space12,
            ),
            child: Row(
              children: [
                Icon(EnjoyIcons.quote, size: 16, color: t.ink3),
                SizedBox(width: t.space8),
                Expanded(
                  child: Text(
                    l10n.craftRewriteYourWords,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.1,
                    ),
                  ),
                ),
                if (isRetranslating)
                  const LoadingIcon(size: 18, strokeWidth: 2)
                else if (showReTranslate)
                  EnjoyButton.ghost(
                    onPressed: onReTranslate,
                    size: EnjoyButtonSize.small,
                    child: Text(l10n.craftReTranslateButton),
                  ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(t.space12, 0, t.space12, t.space12),
            child: _CraftTextField(
              controller: controller,
              focusNode: focusNode,
              enabled: enabled,
              minLines: 3,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}

/// Shared transcript field: recessed fill, hairline outline, continuous
/// corners, and the Aurora focus treatment.
class _CraftTextField extends StatelessWidget {
  const _CraftTextField({
    required this.controller,
    required this.focusNode,
    required this.enabled,
    required this.minLines,
    required this.onChanged,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled;
  final int minLines;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final theme = Theme.of(context);
    final fieldRadius = BorderRadius.circular(t.radiusMd);
    final side = BorderSide(
      color: enabled ? t.line : t.line.withValues(alpha: 0.5),
    );

    return TextField(
      controller: controller,
      focusNode: focusNode,
      enabled: enabled,
      minLines: minLines,
      maxLines: 10,
      textInputAction: TextInputAction.newline,
      style: theme.textTheme.bodyLarge?.copyWith(height: 1.55),
      onChanged: onChanged,
      decoration: InputDecoration(
        filled: true,
        fillColor: t.fill,
        isDense: false,
        contentPadding: EdgeInsets.all(t.space16),
        border: OutlineInputBorder(borderRadius: fieldRadius, borderSide: side),
        enabledBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: side,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: t.brandInk, width: 1.5),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: side,
        ),
      ),
    );
  }
}

class _TargetTextCard extends StatelessWidget {
  const _TargetTextCard({
    required this.controller,
    required this.focusNode,
    required this.targetLabel,
    required this.targetBase,
    required this.theme,
    required this.onChanged,
    required this.enabled,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String targetLabel;
  final String targetBase;
  final ThemeData theme;
  final ValueChanged<String> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final scheme = theme.colorScheme;

    return EnjoyCard(
      elevated: false,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              t.space16,
              t.space16,
              t.space16,
              t.space12,
            ),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: t.space8,
                    vertical: 4,
                  ),
                  decoration: ShapeDecoration(
                    color: t.brandSoft,
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(t.radiusSm),
                    ),
                  ),
                  child: Text(
                    targetBase,
                    style: enjoyMonoStyle(
                      context,
                      size: 12.5,
                      weight: FontWeight.w600,
                      color: t.brandInk,
                    ),
                  ),
                ),
                SizedBox(width: t.space8),
                Expanded(
                  child: Text(
                    targetLabel,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(t.space12, 0, t.space12, t.space12),
            child: _CraftTextField(
              controller: controller,
              focusNode: focusNode,
              enabled: enabled,
              minLines: 4,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionButtons extends StatelessWidget {
  const _ActionButtons({
    required this.state,
    required this.l10n,
    required this.isRetranslating,
    required this.onReRecord,
    required this.onRegenerate,
    required this.onGenerateAudio,
  });

  final CraftJobState state;
  final AppLocalizations l10n;
  final bool isRetranslating;
  final VoidCallback? onReRecord;
  final VoidCallback? onRegenerate;
  final VoidCallback? onGenerateAudio;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EnjoyButton.brand(
          onPressed: onGenerateAudio,
          icon: EnjoyIcons.waveform,
          expand: true,
          child: Text(l10n.craftRewriteGenerateAudio),
        ),
        SizedBox(height: t.space8),
        Row(
          children: [
            Expanded(
              child: EnjoyButton.secondary(
                onPressed: onReRecord,
                icon: EnjoyIcons.mic,
                expand: true,
                child: Text(l10n.craftRewriteReRecord),
              ),
            ),
            SizedBox(width: t.space8),
            Expanded(
              child: EnjoyButton.secondary(
                onPressed: onRegenerate,
                icon: isRetranslating ? null : EnjoyIcons.refresh,
                expand: true,
                child: Text(l10n.craftRewriteRegenerate),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
