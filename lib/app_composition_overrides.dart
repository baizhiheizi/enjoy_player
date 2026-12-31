/// Composition-root Riverpod overrides wiring cross-feature ports at startup.
library;

import 'package:enjoy_player/core/presentation/share_poster_slot.dart';
import 'package:enjoy_player/data/api/services/direct_uploads_api.dart';
import 'package:enjoy_player/data/files/file_storage.dart';
import 'package:enjoy_player/features/cloud/presentation/cloud_library_body.dart';
import 'package:enjoy_player/features/craft/data/craft_audio_cloud_uploader.dart';
import 'package:enjoy_player/features/credits/application/credits_packages_provider.dart';
import 'package:enjoy_player/features/credits/application/credits_summary_provider.dart';
import 'package:enjoy_player/features/player/application/leave_player_session.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/share_poster/presentation/practice_poster_preview_sheet.dart';
import 'package:enjoy_player/features/share_poster/presentation/share_practice_poster_button.dart';
import 'package:enjoy_player/features/subscription/application/credits_refresh_hooks.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_review_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

/// Wires feature-boundary hooks so peer features stay acyclic.
List<Override> buildAppCompositionOverrides() => <Override>[
  creditsWalletHookProvider.overrideWith(
    (ref) => (
      invalidateSummary: () => ref.invalidate(creditsSummaryProvider),
      fetchPermanentAvailable: () async =>
          (await ref.read(creditsSummaryProvider.future)).permanentAvailable,
      invalidatePackages: () => ref.invalidate(creditsPackagesProvider),
    ),
  ),
  craftAudioBlobUploaderFactoryProvider.overrideWithValue(
    (client) => CraftAudioCloudUploader(
      fileStorage: FileStorage(),
      directUploadsApi: DirectUploadsApi(client),
    ),
  ),
  activePlaybackMediaIdProvider.overrideWith(
    (ref) => ref.watch(playerControllerProvider.select((s) => s?.mediaId)),
  ),
  sharePracticePosterButtonBuilderProvider.overrideWithValue(
    ({required mediaId, iconColor, labeled = false}) =>
        SharePracticePosterButton(
          mediaId: mediaId,
          iconColor: iconColor,
          labeled: labeled,
        ),
  ),
  sharePracticePosterOpenerProvider.overrideWithValue(
    showPracticePosterPreviewSheet,
  ),
  practiceOwnsVideoStageProvider.overrideWith(
    (ref) => ref.watch(
      vocabularyReviewSessionProvider.select((s) => s.practiceOwnsVideoStage),
    ),
  ),
];
