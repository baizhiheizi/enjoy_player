/// Busy-aware retry action shared by the lookup surfaces.
library;

import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

enum LookupRetryButtonVariant { inline, callout }

extension _LookupRetryButtonVariantMetrics on LookupRetryButtonVariant {
  double get loadingIconSize => switch (this) {
    LookupRetryButtonVariant.inline => 14,
    LookupRetryButtonVariant.callout => 16,
  };

  double get refreshIconSize => switch (this) {
    LookupRetryButtonVariant.inline => 15,
    LookupRetryButtonVariant.callout => 16,
  };
}

class LookupRetryButton extends StatelessWidget {
  const LookupRetryButton({
    required this.busy,
    required this.onPressed,
    this.variant = LookupRetryButtonVariant.inline,
    super.key,
  });

  final bool busy;
  final VoidCallback? onPressed;
  final LookupRetryButtonVariant variant;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;

    final child = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (busy)
          LoadingIcon(size: variant.loadingIconSize, color: t.brandInk)
        else
          Icon(EnjoyIcons.refresh, size: variant.refreshIconSize),
        SizedBox(width: t.space8 - 2),
        Text(l10n.lookupErrorRetry),
      ],
    );

    return switch (variant) {
      LookupRetryButtonVariant.inline => EnjoyButton.ghost(
        size: EnjoyButtonSize.small,
        onPressed: busy ? null : onPressed,
        child: child,
      ),
      LookupRetryButtonVariant.callout => EnjoyButton.secondary(
        size: EnjoyButtonSize.small,
        onPressed: busy ? null : onPressed,
        child: child,
      ),
    };
  }
}
