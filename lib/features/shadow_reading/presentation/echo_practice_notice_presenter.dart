import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/features/shadow_reading/application/echo_practice_session.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

void showEchoPracticeNotice(
  BuildContext context,
  AppLocalizations l10n,
  EchoPracticeNotice notice,
) {
  switch (notice.kind) {
    case EchoPracticeNoticeKind.micDenied:
      AppNotice.warning(context, l10n.shadowRecordingMicDenied);
    case EchoPracticeNoticeKind.silentTake:
      AppNotice.warning(context, l10n.shadowRecordingSilentWarning);
    case EchoPracticeNoticeKind.fileNotFound:
      AppNotice.error(context, l10n.shadowRecordingFileNotFound);
    case EchoPracticeNoticeKind.saveFailed:
      AppNotice.error(
        context,
        l10n.shadowRecordingSaveFailed(notice.detail ?? ''),
      );
    case EchoPracticeNoticeKind.playbackFailed:
      AppNotice.error(context, l10n.shadowRecordingPlaybackFailed);
  }
}
