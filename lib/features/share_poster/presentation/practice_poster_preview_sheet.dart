/// Preview sheet / desktop modal and orchestration for practice poster share flow.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/platform/file_share_export.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/error_state.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_drag_handle.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/application/player_engine_capabilities.dart';
import 'package:enjoy_player/features/player/application/player_engine_provider.dart';
import 'package:enjoy_player/features/share_poster/application/practice_poster_builder.dart';
import 'package:enjoy_player/features/share_poster/application/practice_poster_echo_frame_capture.dart';
import 'package:enjoy_player/features/share_poster/application/practice_poster_export.dart';
import 'package:enjoy_player/features/share_poster/domain/practice_poster_data.dart';
import 'package:enjoy_player/features/share_poster/presentation/practice_poster_widget.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const double _kDesktopPosterModalWidth = 640;
const double _kDesktopPosterColumnWidth = 300;
const double _kDesktopTwoColumnMinWidth = 560;

Future<void> showPracticePosterPreviewSheet(
  BuildContext context,
  WidgetRef ref, {
  required String mediaId,
}) {
  final t = EnjoyThemeTokens.of(context);
  final wide = MediaQuery.sizeOf(context).width >= t.breakpointMedium;
  if (wide) {
    return showEnjoyDialog<void>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => Dialog(
        insetPadding: EdgeInsets.all(t.space24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: _kDesktopPosterModalWidth,
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.88,
          ),
          child: _PracticePosterPreviewSheet(mediaId: mediaId),
        ),
      ),
    );
  }
  return showEnjoyAdaptiveSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    builder: (ctx) => _PracticePosterPreviewSheet(mediaId: mediaId),
  );
}

class _PracticePosterPreviewSheet extends ConsumerStatefulWidget {
  const _PracticePosterPreviewSheet({required this.mediaId});

  final String mediaId;

  @override
  ConsumerState<_PracticePosterPreviewSheet> createState() =>
      _PracticePosterPreviewSheetState();
}

class _PracticePosterPreviewSheetState
    extends ConsumerState<_PracticePosterPreviewSheet> {
  final _captureKey = GlobalKey();
  PracticePosterData? _data;
  Object? _loadError;
  var _coverReady = false;
  var _exporting = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    if (_loadError != null || _data != null || _coverReady) {
      setState(() {
        _loadError = null;
        _data = null;
        _coverReady = false;
      });
    }
    try {
      final session = ref.read(playerControllerProvider);
      final echo = session?.mediaId == widget.mediaId
          ? ref.read(echoModeProvider)
          : EchoState.inactive;
      final engine = ref.read(playerEngineProvider);
      final PosterCapture? capture = switch (engine) {
        PosterCapture posterCapture => posterCapture,
        _ => null,
      };
      final (echoCoverBytes, rawData) = await (
        capturePracticePosterEchoFrame(
          capture: capture,
          echo: echo,
          session: session,
          mediaId: widget.mediaId,
        ),
        ref.read(practicePosterDataLoaderProvider)(
          mediaId: widget.mediaId,
          echo: echo,
        ),
      ).wait;
      final data = rawData != null && echoCoverBytes != null
          ? rawData.copyWith(echoCoverBytes: echoCoverBytes)
          : rawData;
      if (!mounted) return;
      setState(() {
        _data = data;
        _loadError = data == null ? StateError('no practice') : null;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _loadError = e);
    }
  }

  PracticePosterLabels _labels(AppLocalizations l10n) {
    return PracticePosterLabels(
      tagline: l10n.practicePosterTagline,
      takesLabel: l10n.practicePosterStatTakes,
      sentencesLabel: l10n.practicePosterStatSentences,
      spokenLabel: l10n.practicePosterStatSpoken,
      qrHint: l10n.practicePosterQrHint,
    );
  }

  bool get _canExport =>
      _data != null && _coverReady && !_exporting && _loadError == null;

  Future<void> _onExport() async {
    if (!_canExport) return;
    setState(() => _exporting = true);

    final l10n = AppLocalizations.of(context)!;
    try {
      await WidgetsBinding.instance.endOfFrame;
      await Future<void>.delayed(const Duration(milliseconds: 120));

      final bytes = await captureRepaintBoundaryPng(
        _captureKey,
        settleFrame: false,
      );
      if (!mounted) return;
      if (bytes == null) {
        AppNotice.error(context, l10n.practicePosterExportError);
        return;
      }

      final outcome = await exportPracticePosterPng(bytes);
      if (!mounted) return;

      switch (outcome) {
        case FileShareOutcome.shared:
          AppNotice.success(context, l10n.practicePosterShareSuccess);
          Navigator.of(context).pop();
        case FileShareOutcome.saved:
          AppNotice.success(context, l10n.practicePosterSaveSuccess);
          Navigator.of(context).pop();
        case FileShareOutcome.cancelled:
          break;
        case FileShareOutcome.failed:
          AppNotice.error(context, l10n.practicePosterExportError);
      }
    } on Object {
      if (!mounted) return;
      AppNotice.error(context, l10n.practicePosterExportError);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Widget _buildPosterStage(
    BuildContext context,
    PracticePosterData data,
    AppLocalizations l10n,
    EnjoyThemeTokens t,
  ) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: ClipRSuperellipse(
        borderRadius: BorderRadius.circular(t.radiusCard),
        child: RepaintBoundary(
          key: _captureKey,
          child: PracticePosterWidget(
            data: data,
            labels: _labels(l10n),
            onCoverReady: () {
              if (!mounted || _coverReady) return;
              setState(() => _coverReady = true);
            },
          ),
        ),
      ),
    );
  }

  Widget _buildShareButton(AppLocalizations l10n) {
    return EnjoyButton.brand(
      expand: true,
      icon: _exporting ? null : EnjoyIcons.share,
      onPressed: _canExport ? () => unawaited(_onExport()) : null,
      child: _exporting
          ? const LoadingIcon(size: 20, color: Colors.white)
          : Text(l10n.practicePosterShareAction),
    );
  }

  Widget _buildErrorBody(AppLocalizations l10n, EnjoyThemeTokens t) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: t.space24),
      child: ErrorState(
        message: l10n.practicePosterLoadError,
        onRetry: () => unawaited(_load()),
      ),
    );
  }

  Widget _buildWideDesktop(
    BuildContext context,
    AppLocalizations l10n,
    EnjoyThemeTokens t,
  ) {
    final data = _data;
    return Padding(
      padding: EdgeInsets.all(t.space24),
      child: _loadError != null
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.practicePosterPreviewTitle,
                        style: enjoyDisplayStyle(
                          context,
                          size: 28,
                          color: t.ink,
                        ),
                      ),
                    ),
                    EnjoyIconButton(
                      icon: EnjoyIcons.close,
                      variant: EnjoyButtonVariant.ghost,
                      tooltip: l10n.lookupClose,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                _buildErrorBody(l10n, t),
              ],
            )
          : data == null
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.practicePosterPreviewTitle,
                        style: enjoyDisplayStyle(
                          context,
                          size: 28,
                          color: t.ink,
                        ),
                      ),
                    ),
                    EnjoyIconButton(
                      icon: EnjoyIcons.close,
                      variant: EnjoyButtonVariant.ghost,
                      tooltip: l10n.lookupClose,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                SizedBox(
                  height: 360,
                  child: Center(
                    child: LoadingIcon(
                      size: 28,
                      strokeWidth: 2.5,
                      color: t.brandInk,
                    ),
                  ),
                ),
              ],
            )
          : SizedBox(
              height: math.min(
                540.0,
                math.max(360.0, MediaQuery.sizeOf(context).height * 0.72),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: _kDesktopPosterColumnWidth,
                    child: Center(
                      child: _buildPosterStage(context, data, l10n, t),
                    ),
                  ),
                  SizedBox(width: t.space24),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                l10n.practicePosterPreviewTitle,
                                style: enjoyDisplayStyle(
                                  context,
                                  size: 30,
                                  color: t.ink,
                                ),
                              ),
                            ),
                            EnjoyIconButton(
                              icon: EnjoyIcons.close,
                              variant: EnjoyButtonVariant.ghost,
                              tooltip: l10n.lookupClose,
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                          ],
                        ),
                        SizedBox(height: t.space8),
                        Text(
                          l10n.practicePosterPreviewSubtitle,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: t.ink2, height: 1.55),
                        ),
                        const Spacer(),
                        _buildShareButton(l10n),
                        SizedBox(height: t.space8),
                        EnjoyButton.ghost(
                          expand: true,
                          onPressed: () => Navigator.of(context).pop(),
                          child: Text(l10n.lookupClose),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= _kDesktopTwoColumnMinWidth) {
          return _buildWideDesktop(context, l10n, t);
        }

        final data = _data;
        final sheetMaxHeight = MediaQuery.sizeOf(context).height * 0.92;
        final compactSheet =
            MediaQuery.sizeOf(context).width < t.breakpointCompact;

        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              t.space16,
              compactSheet ? t.space8 : t.space16,
              t.space16,
              t.space16 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: sheetMaxHeight),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (compactSheet) ...[
                    const Center(child: SheetDragHandle()),
                    SizedBox(height: t.space8),
                  ],
                  Row(
                    children: [
                      SizedBox(width: t.iconButtonSizePhone),
                      Expanded(
                        child: Text(
                          l10n.practicePosterPreviewTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: t.ink,
                              ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      EnjoyIconButton(
                        icon: EnjoyIcons.close,
                        variant: EnjoyButtonVariant.ghost,
                        size: t.iconButtonSizePhone,
                        tooltip: l10n.lookupClose,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  SizedBox(height: t.space12),
                  if (_loadError != null)
                    _buildErrorBody(l10n, t)
                  else if (data == null)
                    Expanded(
                      child: Center(
                        child: LoadingIcon(
                          size: 28,
                          strokeWidth: 2.5,
                          color: t.brandInk,
                        ),
                      ),
                    )
                  else ...[
                    Expanded(
                      child: Center(
                        child: _buildPosterStage(context, data, l10n, t),
                      ),
                    ),
                    SizedBox(height: t.space16),
                    _buildShareButton(l10n),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
