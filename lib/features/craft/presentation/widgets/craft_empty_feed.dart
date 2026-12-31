/// Empty Craft feed: brand mark, localized title, and inspiration prompts.
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_logo.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class CraftEmptyFeed extends StatelessWidget {
  const CraftEmptyFeed({
    required this.prompts,
    required this.onSubmitPrompt,
    required this.padding,
    super.key,
  });

  final List<String> prompts;
  final ValueChanged<String> onSubmitPrompt;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: padding,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const EnjoyLogoMark(size: 48, opacity: 0.45),
              SizedBox(height: t.space12),
              Text(
                l10n.craftEmptyTitle,
                textAlign: TextAlign.center,
                style: enjoyDisplayStyle(context, size: 22, color: t.ink),
              ),
              SizedBox(height: t.space16),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: t.space8,
                runSpacing: t.space8,
                children: [
                  for (final prompt in prompts)
                    _InspirationChip(
                      label: prompt,
                      onTap: () => onSubmitPrompt(prompt),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InspirationChip extends StatelessWidget {
  const _InspirationChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return EnjoyPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(t.radiusTile),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: t.space12,
          vertical: t.space8,
        ),
        decoration: ShapeDecoration(
          color: t.paper,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(t.radiusTile),
            side: BorderSide(color: t.line),
          ),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: t.ink),
        ),
      ),
    );
  }
}
