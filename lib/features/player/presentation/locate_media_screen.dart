/// Prompts the user to pick a local file when synced metadata has no path on
/// this device (`DLocate` board).
library;

import 'package:cross_file/cross_file.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/layout/enjoy_page_kind.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_icon_tile.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_page.dart';
import 'package:enjoy_player/data/files/media_resolver.dart';
import 'package:enjoy_player/features/library/domain/media.dart';
import 'package:enjoy_player/features/player/application/open_media_provider.dart';
import 'package:enjoy_player/features/player/domain/media_relocate_exception.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

String _formatExpectedSize(int? bytes) {
  if (bytes == null) return '';
  if (bytes < 1024) return '$bytes B';
  final kb = bytes / 1024;
  if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
  final mb = kb / 1024;
  if (mb < 1024) return '${mb.toStringAsFixed(1)} MB';
  final gb = mb / 1024;
  return '${gb.toStringAsFixed(2)} GB';
}

class LocateMediaScreen extends ConsumerStatefulWidget {
  const LocateMediaScreen({required this.info, super.key});

  final MediaNeedsRelocateException info;

  @override
  ConsumerState<LocateMediaScreen> createState() => _LocateMediaScreenState();
}

class _LocateMediaScreenState extends ConsumerState<LocateMediaScreen> {
  bool _working = false;

  void _handleBack() {
    if (_working) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.library);
    }
  }

  Future<void> _onChooseFile() async {
    final l10n = AppLocalizations.of(context)!;
    setState(() => _working = true);
    try {
      final allowed = widget.info.kind == MediaKind.video
          ? kFilePickerLocalVideoExtensions
          : kFilePickerLocalAudioExtensions;
      final pick = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: allowed,
      );
      if (pick == null) return;
      final path = pick.path;
      if (path == null || path.isEmpty) return;
      if (!mounted) return;

      final pickedName = pick.name;
      final extOk = widget.info.kind == MediaKind.video
          ? isVideoFileName(pickedName)
          : isAudioFileName(pickedName);
      if (!extOk) {
        if (!mounted) return;
        AppNotice.error(context, l10n.importUnsupportedFileType);
        return;
      }

      try {
        await relocateAndOpenMedia(
          ProviderScope.containerOf(context, listen: false),
          widget.info.mediaId,
          XFile(path, name: pick.name),
        );
      } on AppFailure {
        if (!mounted) return;
        AppNotice.error(context, l10n.mediaLocateHashMismatch);
      }
    } finally {
      if (mounted) {
        setState(() => _working = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final sizeLabel = _formatExpectedSize(widget.info.expectedSize);
    final sizeLine = sizeLabel.isEmpty
        ? l10n.mediaLocateSizeUnknown
        : l10n.mediaLocateExpectedSize(sizeLabel);

    return EnjoyPage(
      kind: EnjoyPageKind.hub,
      title: l10n.mediaLocateTitle,
      showBack: true,
      onBack: _handleBack,
      backgroundColor: t.ground,
      body: (context, metrics) => Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: metrics.horizontalInset,
            vertical: t.space32,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: EnjoyCard(
              padding: EdgeInsets.all(t.space24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      EnjoyIconTile(
                        icon: widget.info.kind == MediaKind.video
                            ? EnjoyIcons.video
                            : EnjoyIcons.audio,
                        tone: EnjoyIconTileTone.original,
                      ),
                      SizedBox(width: t.space12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.info.title,
                              style: tt.titleLarge?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: t.ink,
                              ),
                            ),
                            SizedBox(height: t.space4),
                            Text(
                              sizeLine,
                              style: tt.labelSmall?.copyWith(
                                fontSize: 12.5,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                                color: t.ink3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: t.space20),
                  Text(
                    l10n.mediaLocateBody,
                    style: tt.bodyMedium?.copyWith(color: t.ink2, height: 1.55),
                  ),
                  SizedBox(height: t.space24),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: EnjoyButton.primary(
                      onPressed: _working ? null : _onChooseFile,
                      icon: _working ? null : EnjoyIcons.folder,
                      child: _working
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Builder(
                                  builder: (ctx) => LoadingIcon(
                                    size: 16,
                                    strokeWidth: 2,
                                    color: IconTheme.of(ctx).color ?? t.ink2,
                                  ),
                                ),
                                SizedBox(width: t.space8),
                                Text(l10n.importingMedia),
                              ],
                            )
                          : Text(l10n.mediaLocateChooseFile),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
