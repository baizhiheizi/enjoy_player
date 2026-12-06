/// Shared uncancellable progress-dialog lifecycle for long-running work.
library;

import 'dart:async';

import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Runs [work] behind a blocking progress dialog on the root navigator.
///
/// The dialog is uncancellable (`PopScope(canPop: false)`, non-dismissible
/// barrier) and [label] resolves against the dialog's own [BuildContext] so
/// the localized string is read after the dialog mounts. One frame is flushed
/// before [work] starts so the dialog is on screen first. On completion —
/// including when [work] throws — the dialog pops on a later frame and the
/// returned future settles one frame after that pop, so follow-up navigation
/// in the caller never hits a locked navigator (after native pickers or
/// activity resume the navigator can still be locked when [work] ends).
Future<T> runWithBlockingProgress<T>({
  required BuildContext context,
  required String Function(AppLocalizations l10n) label,
  required Future<T> Function() work,
}) async {
  unawaited(
    showEnjoyDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      builder: (dialogContext) {
        final l10n = AppLocalizations.of(dialogContext)!;
        return PopScope(
          canPop: false,
          child: AlertDialog(
            content: Row(
              children: [
                const LoadingIcon(size: 24, strokeWidth: 2.5),
                SizedBox(width: EnjoyThemeTokens.of(dialogContext).space20),
                Expanded(child: Text(label(l10n))),
              ],
            ),
          ),
        );
      },
    ),
  );
  await WidgetsBinding.instance.endOfFrame;

  try {
    return await work();
  } finally {
    if (context.mounted) {
      await dismissBlockingProgressDialog(context);
    }
  }
}

/// Pops the dialog shown by [runWithBlockingProgress] on the next frame and
/// settles one frame after the pop. No-op when [context] is unmounted.
Future<void> dismissBlockingProgressDialog(BuildContext context) async {
  if (!context.mounted) return;
  await WidgetsBinding.instance.endOfFrame;
  if (!context.mounted) return;
  final nav = Navigator.of(context, rootNavigator: true);
  if (nav.canPop()) nav.pop();
  await WidgetsBinding.instance.endOfFrame;
}
