/// Predicted AI track id for auto-translate picker radio state.
library;

import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/media_target_resolver.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/transcript/domain/auto_translate.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'auto_translate_selection_providers.g.dart';

/// Predicted AI track id for picker radio value (may not exist in DB yet).
@riverpod
Future<String?> autoTranslateSelectionId(Ref ref, String mediaId) async {
  final auth = ref.watch(authCtrlProvider).value;
  if (auth is! AuthSignedIn) return null;
  final native = ref
      .watch(appPreferencesCtrlProvider)
      .value
      ?.effectiveNativeLanguage;
  if (native == null || native.isEmpty) return null;

  final db = ref.read(appDatabaseProvider);
  final tt = await dexieTargetTypeForId(db, mediaId);
  if (tt == null) return null;

  return autoTranslateAiTrackId(
    targetType: tt,
    mediaId: mediaId,
    targetLanguage: native,
  );
}
