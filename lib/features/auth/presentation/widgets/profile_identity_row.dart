/// Read-only labeled identity row with optional copy affordance.
library;

import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class ProfileIdentityRow extends StatelessWidget {
  const ProfileIdentityRow({
    required this.label,
    required this.value,
    this.copyable = false,
    this.displayValue,
    this.mono = false,
    this.muted = false,
    super.key,
  });

  final String label;

  /// Copied verbatim; shown unless [displayValue] is set.
  final String value;
  final bool copyable;

  /// Grouped / formatted form shown in place of [value].
  final String? displayValue;

  /// Geist Mono, for IDs.
  final bool mono;

  /// Secondary muted ink for unlinked / empty values.
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final valueColor = muted ? t.ink3 : t.ink;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: t.space16, vertical: t.space12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label, style: tt.labelMedium?.copyWith(color: t.ink3)),
                SizedBox(height: t.space4),
                SelectableText(
                  displayValue ?? value,
                  style: mono
                      ? enjoyMonoStyle(
                          context,
                          size: 15,
                          weight: FontWeight.w600,
                          color: valueColor,
                        )
                      : tt.bodyLarge?.copyWith(
                          color: valueColor,
                          fontWeight: muted ? FontWeight.w400 : FontWeight.w500,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                ),
              ],
            ),
          ),
          if (copyable && value.isNotEmpty)
            EnjoyIconButton(
              icon: EnjoyIcons.copy,
              variant: EnjoyButtonVariant.ghost,
              tooltip: l10n.profileCopyField(label),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: value));
                if (context.mounted) {
                  AppNotice.success(context, l10n.profileCopied);
                }
              },
            ),
        ],
      ),
    );
  }
}
