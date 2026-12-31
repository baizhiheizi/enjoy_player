/// Adaptive contact sheet listing developer channels — tap any row to copy.
library;

import 'dart:async';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_icon_tile.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_header.dart';
import 'package:enjoy_player/domain/app_links.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the adaptive developer contact modal (Email / WeChat / Mixin).
Future<void> showDeveloperContactSheet(BuildContext context) {
  return showEnjoyAdaptiveSheet<void>(
    context: context,
    builder: (_) => const _DeveloperContactSheetBody(),
  );
}

class _DeveloperContactSheetBody extends StatefulWidget {
  const _DeveloperContactSheetBody();

  @override
  State<_DeveloperContactSheetBody> createState() =>
      _DeveloperContactSheetBodyState();
}

class _DeveloperContactSheetBodyState
    extends State<_DeveloperContactSheetBody> {
  String? _copiedValue;
  String? _copiedMessage;
  Timer? _resetTimer;

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  Future<void> _copy(String value, String message) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    _resetTimer?.cancel();
    setState(() {
      _copiedValue = value;
      _copiedMessage = message;
    });
    _resetTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      setState(() {
        _copiedValue = null;
        _copiedMessage = null;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final mq = MediaQuery.of(context);
    final compact = mq.size.width < t.breakpointCompact;
    final bottomInset = compact ? mq.padding.bottom : 0.0;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: compact ? double.infinity : t.modalMaxWidth,
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.only(bottom: t.space16 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (compact)
              SheetHeader(
                title: l10n.settingsAboutContactTitle,
                subtitle: l10n.settingsAboutContactSubtitle,
              )
            else
              Padding(
                padding: EdgeInsets.fromLTRB(
                  t.space24,
                  t.space20,
                  t.space16,
                  t.space12,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.settingsAboutContactTitle,
                            style: enjoyDisplayStyle(
                              context,
                              size: 22,
                              color: t.ink,
                            ),
                          ),
                          SizedBox(height: t.space4),
                          Text(
                            l10n.settingsAboutContactSubtitle,
                            style: tt.bodySmall?.copyWith(color: t.ink2),
                          ),
                        ],
                      ),
                    ),
                    EnjoyIconButton(
                      icon: EnjoyIcons.close,
                      variant: EnjoyButtonVariant.ghost,
                      size: 36,
                      tooltip: MaterialLocalizations.of(context)
                          .closeButtonLabel,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: t.space12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _ContactCopyRow(
                    icon: EnjoyIcons.mail,
                    label: l10n.settingsAboutContactEmailLabel,
                    value: kDeveloperContactEmail,
                    copied: _copiedValue == kDeveloperContactEmail,
                    copiedLabel: l10n.profileCopied,
                    onCopy: () => unawaited(
                      _copy(
                        kDeveloperContactEmail,
                        l10n.settingsAboutContactCopiedEmail,
                      ),
                    ),
                  ),
                  _ContactCopyRow(
                    icon: EnjoyIcons.chat,
                    label: l10n.settingsAboutContactWeChatLabel,
                    value: kDeveloperContactWeChatId,
                    copied: _copiedValue == kDeveloperContactWeChatId,
                    copiedLabel: l10n.profileCopied,
                    onCopy: () => unawaited(
                      _copy(
                        kDeveloperContactWeChatId,
                        l10n.settingsAboutContactCopiedWeChat,
                      ),
                    ),
                  ),
                  _ContactCopyRow(
                    icon: EnjoyIcons.tag,
                    label: l10n.settingsAboutContactMixinLabel,
                    value: kDeveloperContactMixinId,
                    copied: _copiedValue == kDeveloperContactMixinId,
                    copiedLabel: l10n.profileCopied,
                    onCopy: () => unawaited(
                      _copy(
                        kDeveloperContactMixinId,
                        l10n.settingsAboutContactCopiedMixin,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_copiedMessage != null)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  t.space20,
                  t.space12,
                  t.space20,
                  0,
                ),
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: t.brandSoft,
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(t.radiusMd),
                    ),
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: t.space12,
                      vertical: t.space8,
                    ),
                    child: Row(
                      children: [
                        Icon(EnjoyIcons.check, size: 15, color: t.brandInk),
                        SizedBox(width: t.space8),
                        Expanded(
                          child: Text(
                            _copiedMessage!,
                            style: tt.labelMedium?.copyWith(
                              color: t.brandInk,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ContactCopyRow extends StatelessWidget {
  const _ContactCopyRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.copied,
    required this.copiedLabel,
    required this.onCopy,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool copied;
  final String copiedLabel;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;

    return EnjoyPressable(
      borderRadius: BorderRadius.circular(t.radiusMd),
      onTap: Haptics.wrapTap(context, onCopy),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: t.space12,
          vertical: t.space12,
        ),
        child: Row(
          children: [
            EnjoyIconTile(icon: icon, tone: EnjoyIconTileTone.brand, size: 36),
            SizedBox(width: t.space12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: tt.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      letterSpacing: enjoyLetterSpacing(context, -0.1),
                      color: t.ink,
                    ),
                  ),
                  SizedBox(height: t.space4 / 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: enjoyMonoStyle(context, size: 13, color: t.ink2),
                  ),
                ],
              ),
            ),
            SizedBox(width: t.space8),
            if (copied)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: ShapeDecoration(
                  color: t.brandSoft,
                  shape: const StadiumBorder(),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(EnjoyIcons.check, size: 14, color: t.brandInk),
                    const SizedBox(width: 4),
                    Text(
                      copiedLabel,
                      style: tt.labelSmall?.copyWith(
                        color: t.brandInk,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              )
            else
              Icon(EnjoyIcons.copy, size: 18, color: t.ink3),
          ],
        ),
      ),
    );
  }
}
