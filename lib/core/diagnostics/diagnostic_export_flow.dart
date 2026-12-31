/// User-initiated diagnostic zip export (save / share dialog).
library;

import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'package:enjoy_player/core/diagnostics/diagnostic_export.dart';
import 'package:enjoy_player/core/format/cached_date_format.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/platform/file_share_export.dart';
import 'package:enjoy_player/core/platform/package_info_provider.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

Future<void> exportDiagnosticReport(
  BuildContext context, {
  Future<PackageInfo> Function()? packageInfoLoader,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final locale = Localizations.localeOf(context).toLanguageTag();
  try {
    final info = await (packageInfoLoader ?? loadPackageInfo)();
    final manifest = defaultExportManifest(
      appVersion: info.version,
      buildNumber: info.buildNumber,
      locale: locale,
    );
    final zipBytes = await buildDiagnosticExportZip(manifest: manifest);
    if (zipBytes.isEmpty) {
      throw StateError('Diagnostic export zip was empty');
    }
    final date = cachedDateFormat('yyyy-MM-dd').format(DateTime.now());
    final fileName = 'EnjoyPlayer-diagnostics-$date.zip';

    final outcome = await saveOrShareBytes(
      bytes: zipBytes,
      fileName: fileName,
      mimeType: 'application/zip',
      dialogTitle: l10n.settingsDiagnosticsExportTitle,
    );
    if (!context.mounted) return;
    switch (outcome) {
      case FileShareOutcome.saved:
      case FileShareOutcome.shared:
        AppNotice.success(context, l10n.settingsDiagnosticsExportSuccess);
      case FileShareOutcome.failed:
        AppNotice.error(context, l10n.settingsDiagnosticsExportError);
      case FileShareOutcome.cancelled:
        break;
    }
  } on Object {
    if (!context.mounted) return;
    AppNotice.error(context, l10n.settingsDiagnosticsExportError);
  }
}
