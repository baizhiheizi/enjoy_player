/// Composition slot allowing player and shadow reading chrome to render the
/// share-practice-poster action without importing `share_poster` directly.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Builder signature wired in `app_composition_overrides.dart`.
typedef SharePracticePosterButtonBuilder = Widget Function({
  required String mediaId,
  Color? iconColor,
  bool labeled,
});

/// Optional share-poster button builder; `null` renders nothing.
final sharePracticePosterButtonBuilderProvider =
    Provider<SharePracticePosterButtonBuilder?>((ref) => null);

/// Renders the wired share-poster button, or an empty box when unwired.
class SharePracticePosterSlot extends ConsumerWidget {
  const SharePracticePosterSlot({
    required this.mediaId,
    this.iconColor,
    this.labeled = false,
    super.key,
  });

  final String mediaId;
  final Color? iconColor;
  final bool labeled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final builder = ref.watch(sharePracticePosterButtonBuilderProvider);
    if (builder == null) return const SizedBox.shrink();
    return builder(mediaId: mediaId, iconColor: iconColor, labeled: labeled);
  }
}
