/// Shared header for the pronunciation-assessment result surfaces.
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Title and close affordance shared by the wide [AssessmentResultDialog]
/// and the narrow [AssessmentResultSheet].
class AssessmentResultHeader extends StatelessWidget {
  const AssessmentResultHeader({
    required this.padding,
    this.takeNumber,
    super.key,
  });

  final EdgeInsetsGeometry padding;
  final int? takeNumber;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final number = takeNumber;
    final title = number != null
        ? l10n.takeAssessmentTitle(number)
        : l10n.assessmentTitle;

    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tt.titleLarge?.copyWith(color: t.ink),
            ),
          ),
          IconButton(
            tooltip: MaterialLocalizations.of(context).closeButtonLabel,
            style: IconButton.styleFrom(
              minimumSize: const Size.square(48),
              fixedSize: const Size.square(48),
            ),
            onPressed: () => Navigator.of(context).pop(),
            icon: Icon(EnjoyIcons.close, color: t.ink2),
          ),
        ],
      ),
    );
  }
}
