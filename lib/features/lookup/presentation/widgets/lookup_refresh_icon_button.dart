library;

import 'package:enjoy_player/core/platform/mobile_platform.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/lookup/presentation/widgets/latched_retry_state.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Header-area refresh control for lookup sheet sections (cache bust + refetch).
///
/// Shows a spinner and ignores taps while [isRetrying] is true or immediately
/// after a tap until the parent reports loading (responsive feedback).
class LookupRefreshIconButton extends ParentRetryWidget {
  const LookupRefreshIconButton({
    required this.l10n,
    required super.onRetry,
    super.isRetrying,
    super.key,
  });

  final AppLocalizations l10n;

  @override
  State<LookupRefreshIconButton> createState() =>
      _LookupRefreshIconButtonState();
}

class _LookupRefreshIconButtonState extends State<LookupRefreshIconButton>
    with LatchedRetryState<LookupRefreshIconButton> {
  @override
  Widget build(BuildContext context) {
    final busy = retryBusy;
    final t = EnjoyThemeTokens.of(context);
    final hitSize = isMobilePlatform ? t.iconButtonSizePhone : 36.0;

    return IconButton(
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: EdgeInsets.zero,
        minimumSize: Size(hitSize, hitSize),
        fixedSize: Size(hitSize, hitSize),
        iconSize: 18,
      ),
      tooltip: busy ? null : widget.l10n.lookupRefresh,
      onPressed: busy ? null : retry,
      icon: busy
          ? LoadingIcon(size: 16, color: t.brandInk)
          : Icon(EnjoyIcons.refresh, size: 18, color: t.ink2),
    );
  }
}
