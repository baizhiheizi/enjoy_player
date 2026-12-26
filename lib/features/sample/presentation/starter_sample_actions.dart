/// UI launcher for the bundled starter sample (import + notice + navigation).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/core/routing/player_navigation.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/sample/application/starter_sample_launcher.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

final _sampleLog = logNamed('starter_sample');

Future<void> launchStarterSample(
  BuildContext context,
  WidgetRef ref, {
  String entryPath = AnalyticsEvents.entryPathSample,
}) async {
  logHomeEntrySelected(entryPath, ref: ref);
  final l10n = AppLocalizations.of(context)!;
  final localeTag = Localizations.localeOf(context).toLanguageTag();
  final auth = ref.read(authCtrlProvider).valueOrNull;
  final userId = auth is AuthSignedIn ? auth.profile.id : 'local';
  try {
    final result = await ref
        .read(starterSampleLauncherProvider)
        .ensureImported(userId: userId, localeTag: localeTag);
    if (!context.mounted) return;
    final request = ref
        .read(starterSampleLauncherProvider)
        .firstLineLaunchRequest(
          mediaId: result.mediaId,
          manifest: result.manifest,
        );
    openPlayerLaunch(context, request);
  } catch (e, st) {
    _sampleLog.warning('Failed to launch starter sample', e, st);
    if (!context.mounted) return;
    AppNotice.error(context, l10n.homeSampleLaunchFailed);
  }
}
