import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Trailing Cancel + Save pair for the profile edit / preferences forms.
/// Cancel pops the route; Save shows a spinner while [saving].
class ProfileFormActions extends StatelessWidget {
  const ProfileFormActions({
    required this.saving,
    required this.saveLabel,
    required this.onSave,
    this.saveEnabled = true,
    this.showCancel = true,
    super.key,
  });

  final bool saving;
  final String saveLabel;
  final VoidCallback onSave;
  final bool saveEnabled;
  final bool showCancel;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final navigator = Navigator.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (showCancel && navigator.canPop()) ...[
          EnjoyButton.secondary(
            onPressed: saving ? null : navigator.maybePop,
            child: Text(l10n.authCancel),
          ),
          SizedBox(width: t.space8),
        ],
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 112),
          child: EnjoyButton.brand(
            onPressed: (saving || !saveEnabled) ? null : onSave,
            child: saving ? const LoadingIcon(size: 18) : Text(saveLabel),
          ),
        ),
      ],
    );
  }
}
