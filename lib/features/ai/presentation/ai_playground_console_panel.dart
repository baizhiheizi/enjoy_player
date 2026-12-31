/// Output console for the AI playground (entry value type + empty/loaded views).
library;

import 'dart:async';

import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_logo.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const double _consoleViewportHeight = 320;

class PlaygroundConsoleEntry {
  PlaygroundConsoleEntry(this.text, {required this.isError, DateTime? at})
    : at = at ?? DateTime.now();

  final String text;
  final bool isError;
  final DateTime at;
}

class PlaygroundConsolePanel extends StatelessWidget {
  const PlaygroundConsolePanel({
    required this.entries,
    this.expandHeight = false,
    super.key,
  });

  final List<PlaygroundConsoleEntry> entries;
  final bool expandHeight;

  String _formatTimestamp(DateTime at) {
    final h = at.hour.toString().padLeft(2, '0');
    final m = at.minute.toString().padLeft(2, '0');
    final s = at.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;

    if (entries.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.symmetric(
            vertical: t.space24,
            horizontal: t.space12,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const EnjoyLogoMark(size: 40, opacity: 0.35),
              SizedBox(height: t.space12),
              Text(
                l10n.aiPlaygroundOutputEmpty,
                textAlign: TextAlign.center,
                style: tt.bodySmall?.copyWith(color: t.ink3, height: 1.4),
              ),
            ],
          ),
        ),
      );
    }

    final list = ListView.separated(
      padding: EdgeInsets.zero,
      itemCount: entries.length,
      separatorBuilder: (_, _) => Padding(
        padding: EdgeInsets.symmetric(vertical: t.space12),
        child: Divider(height: 1, thickness: 1, color: t.line),
      ),
      itemBuilder: (context, index) {
        final entry = entries[entries.length - 1 - index];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  _formatTimestamp(entry.at),
                  style: enjoyMonoStyle(context, size: 11, color: t.ink3),
                ),
                const Spacer(),
                EnjoyIconButton(
                  icon: EnjoyIcons.copy,
                  variant: EnjoyButtonVariant.ghost,
                  size: MediaQuery.sizeOf(context).width < t.breakpointCompact
                      ? t.iconButtonSizePhone
                      : 32,
                  tooltip: l10n.lookupCopy,
                  onPressed: () {
                    unawaited(
                      Clipboard.setData(ClipboardData(text: entry.text)),
                    );
                    AppNotice.info(context, l10n.recoveryCopiedToClipboard);
                  },
                ),
              ],
            ),
            SizedBox(height: t.space4),
            SelectableText(
              entry.text,
              style: enjoyMonoStyle(
                context,
                size: 12.5,
                color: entry.isError ? t.danger : t.ink,
              ),
            ),
          ],
        );
      },
    );

    if (expandHeight) return list;
    return SizedBox(height: _consoleViewportHeight, child: list);
  }
}
