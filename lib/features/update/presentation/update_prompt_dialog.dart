/// Optional and mandatory update dialogs with download progress.
library;

import 'dart:async';

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_logo.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/features/update/domain/update_types.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Starts applying an update and yields progress for the prompt UI.
typedef UpdateApplyStreamFactory = Stream<UpdateInstallProgress> Function();

/// Cancels an in-flight update download when supported.
typedef UpdateCancelCallback = Future<void> Function();

Future<void> showUpdatePromptDialog({
  required BuildContext context,
  required AppRelease release,
  required UpdateApplyStreamFactory onApply,
  required VoidCallback onLater,
  VoidCallback? onDismiss,
  UpdateCancelCallback? onCancelApply,
}) {
  final mandatory = release.severity == UpdateSeverity.mandatory;

  return showEnjoyDialog<void>(
    context: context,
    barrierDismissible: !mandatory,
    builder: (ctx) {
      return UpdatePromptDialog(
        release: release,
        onApply: onApply,
        onLater: onLater,
        onDismiss: onDismiss,
        onCancelApply: onCancelApply,
      );
    },
  );
}

class UpdatePromptDialog extends StatefulWidget {
  const UpdatePromptDialog({
    required this.release,
    required this.onApply,
    required this.onLater,
    this.onDismiss,
    this.onCancelApply,
    super.key,
  });

  final AppRelease release;
  final UpdateApplyStreamFactory onApply;
  final VoidCallback onLater;
  final VoidCallback? onDismiss;
  final UpdateCancelCallback? onCancelApply;

  @override
  State<UpdatePromptDialog> createState() => _UpdatePromptDialogState();
}

class _UpdatePromptDialogState extends State<UpdatePromptDialog> {
  UpdateInstallProgress? _progress;
  StreamSubscription<UpdateInstallProgress>? _subscription;
  var _starting = false;
  var _allowProgrammaticClose = false;

  bool get _mandatory => widget.release.severity == UpdateSeverity.mandatory;

  bool get _busy {
    final phase = _progress?.phase;
    return _starting ||
        phase == UpdateInstallPhase.preparing ||
        phase == UpdateInstallPhase.downloading ||
        phase == UpdateInstallPhase.verifying ||
        phase == UpdateInstallPhase.openingInstaller;
  }

  bool get _failed => _progress?.phase == UpdateInstallPhase.failed;

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    _subscription = null;
    super.dispose();
  }

  void _startApply() {
    if (_busy) return;
    unawaited(_subscription?.cancel());
    _subscription = null;

    setState(() {
      _starting = true;
      _progress = const UpdateInstallProgress.preparing();
    });

    _subscription = widget.onApply().listen(
      _onProgress,
      onError: (Object e, StackTrace st) {
        _onProgress(
          UpdateInstallProgress.failed(
            reason: UpdateInstallFailureReason.internal,
            detail: e.toString(),
          ),
        );
      },
      onDone: () {
        if (!mounted) return;
        final phase = _progress?.phase;
        if (phase == UpdateInstallPhase.openingInstaller ||
            phase == UpdateInstallPhase.completed) {
          _closeDialog();
        }
      },
      cancelOnError: false,
    );
  }

  void _onProgress(UpdateInstallProgress progress) {
    if (!mounted) return;
    setState(() {
      _starting = false;
      _progress = progress;
    });
    if (progress.phase == UpdateInstallPhase.completed) {
      _closeDialog();
    }
  }

  void _closeDialog() {
    if (!mounted) return;
    if (!_mandatory) {
      Navigator.of(context).pop();
      return;
    }
    if (_allowProgrammaticClose) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _allowProgrammaticClose = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).pop();
    });
  }

  void _cancelBusy() {
    unawaited(_subscription?.cancel());
    _subscription = null;

    final cancel = widget.onCancelApply;
    if (cancel != null) {
      unawaited(cancel());
    }
    if (!mounted) return;
    if (_mandatory) {
      setState(() {
        _starting = false;
        _progress = null;
      });
      return;
    }
    _closeDialog();
  }

  void _closeOptional({required VoidCallback after}) {
    if (_busy) return;
    _closeDialog();
    after();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final notes = widget.release.manifest.notes.trim();
    final showDismissClose = !_mandatory && !_busy && widget.onDismiss != null;

    return PopScope(
      canPop: !_mandatory || _allowProgrammaticClose,
      child: AlertDialog(
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const EnjoyLogo(size: 44),
                const Spacer(),
                if (showDismissClose)
                  EnjoyIconButton(
                    key: const ValueKey('update-prompt-dismiss'),
                    icon: EnjoyIcons.close,
                    variant: EnjoyButtonVariant.ghost,
                    tooltip: l10n.updateDismiss,
                    onPressed: () => _closeOptional(after: widget.onDismiss!),
                  ),
              ],
            ),
            SizedBox(height: t.space12),
            Text(
              _mandatory
                  ? l10n.updateMandatoryTitle
                  : l10n.updateAvailableTitle,
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: t.modalMaxWidth),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.updateVersionLine(
                  widget.release.currentVersion,
                  widget.release.manifest.version,
                ),
                style: tt.bodySmall?.copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: t.ink2,
                ),
              ),
              if (notes.isNotEmpty && !_busy && !_failed) ...[
                SizedBox(height: t.space12),
                DecoratedBox(
                  decoration: ShapeDecoration(
                    color: t.ground,
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(t.radiusMd),
                      side: BorderSide(color: t.line),
                    ),
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 220),
                    child: SingleChildScrollView(
                      padding: EdgeInsets.all(t.space12),
                      child: Text(
                        notes,
                        style: tt.bodyMedium?.copyWith(
                          color: t.ink2,
                          height: 1.48,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              if (_busy || _failed) ...[
                SizedBox(height: t.space16),
                DecoratedBox(
                  key: const ValueKey('update-progress-well'),
                  decoration: ShapeDecoration(
                    color: t.ground,
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(t.radiusLg),
                      side: BorderSide(
                        color: _failed
                            ? t.danger.withValues(alpha: 0.4)
                            : t.line,
                      ),
                    ),
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(t.space12),
                    child: _UpdateProgressBody(
                      progress: _progress,
                      l10n: l10n,
                      tokens: t,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: _buildActions(l10n),
      ),
    );
  }

  List<Widget> _buildActions(AppLocalizations l10n) {
    if (_busy) {
      return [
        EnjoyButton.ghost(
          onPressed: _cancelBusy,
          child: Text(l10n.updateCancel),
        ),
      ];
    }
    if (_failed) {
      return [
        if (!_mandatory)
          EnjoyButton.secondary(
            onPressed: () => _closeOptional(after: widget.onLater),
            child: Text(l10n.updateLater),
          ),
        EnjoyButton.brand(
          onPressed: _startApply,
          child: Text(l10n.updateRetry),
        ),
      ];
    }

    return [
      if (!_mandatory)
        EnjoyButton.secondary(
          onPressed: () => _closeOptional(after: widget.onLater),
          child: Text(l10n.updateLater),
        ),
      EnjoyButton.brand(onPressed: _startApply, child: Text(l10n.updateNow)),
    ];
  }
}

class _UpdateProgressBody extends StatelessWidget {
  const _UpdateProgressBody({
    required this.progress,
    required this.l10n,
    required this.tokens,
  });

  final UpdateInstallProgress? progress;
  final AppLocalizations l10n;
  final EnjoyThemeTokens tokens;

  @override
  Widget build(BuildContext context) {
    final p = progress;
    if (p == null) {
      return const SizedBox.shrink();
    }

    final t = tokens;
    final tt = Theme.of(context).textTheme;

    if (p.phase == UpdateInstallPhase.failed) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(EnjoyIcons.error, size: 18, color: t.danger),
          ),
          SizedBox(width: t.space8),
          Expanded(
            child: Text(
              _failureMessage(l10n, p.failureReason),
              style: tt.bodyMedium?.copyWith(color: t.danger, height: 1.4),
            ),
          ),
        ],
      );
    }

    final showDeterminate = p.phase == UpdateInstallPhase.downloading;
    if (showDeterminate) {
      final fraction = (p.percent ?? 0).clamp(0.0, 1.0);
      final pct = (fraction * 100).round().clamp(0, 100);
      return Semantics(
        label: l10n.updateDownloading(pct),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.updateDownloadingStatus,
                    style: tt.bodyMedium?.copyWith(color: t.ink),
                  ),
                ),
                SizedBox(width: t.space8),
                Text(
                  '$pct%',
                  style: enjoyMonoStyle(
                    context,
                    size: 12.5,
                    weight: FontWeight.w600,
                    color: t.ink2,
                  ),
                ),
              ],
            ),
            SizedBox(height: t.space12),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: Container(
                key: const ValueKey('update-determinate-bar'),
                height: 6,
                color: t.sunk,
                alignment: AlignmentDirectional.centerStart,
                child: FractionallySizedBox(
                  widthFactor: fraction,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(gradient: t.logo),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final statusText = switch (p.phase) {
      UpdateInstallPhase.preparing => l10n.updatePreparing,
      UpdateInstallPhase.verifying => l10n.updateVerifying,
      UpdateInstallPhase.openingInstaller => l10n.updateOpeningInstaller,
      UpdateInstallPhase.completed => l10n.updateOpeningInstaller,
      UpdateInstallPhase.canceled => l10n.updatePreparing,
      UpdateInstallPhase.downloading => l10n.updateDownloadingStatus,
      UpdateInstallPhase.failed => l10n.updateErrorGeneric,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(statusText, style: tt.bodyMedium?.copyWith(color: t.ink)),
        if (p.phase == UpdateInstallPhase.preparing ||
            p.phase == UpdateInstallPhase.verifying ||
            p.phase == UpdateInstallPhase.openingInstaller) ...[
          SizedBox(height: t.space12),
          LinearProgressIndicator(
            minHeight: 5,
            backgroundColor: t.sunk,
            color: t.brandInk,
            borderRadius: BorderRadius.circular(3),
          ),
        ],
      ],
    );
  }

  String _failureMessage(
    AppLocalizations l10n,
    UpdateInstallFailureReason? reason,
  ) {
    return switch (reason) {
      UpdateInstallFailureReason.download => l10n.updateErrorDownload,
      UpdateInstallFailureReason.checksum => l10n.updateErrorChecksum,
      UpdateInstallFailureReason.permission => l10n.updateErrorPermission,
      UpdateInstallFailureReason.alreadyRunning =>
        l10n.updateErrorAlreadyRunning,
      UpdateInstallFailureReason.installation => l10n.updateErrorInstallation,
      UpdateInstallFailureReason.canceled => l10n.updateErrorGeneric,
      UpdateInstallFailureReason.internal => l10n.updateErrorGeneric,
      UpdateInstallFailureReason.unknown => l10n.updateErrorGeneric,
      null => l10n.updateErrorGeneric,
    };
  }
}
