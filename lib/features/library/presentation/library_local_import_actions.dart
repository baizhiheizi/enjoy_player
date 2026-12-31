/// Local file picker and batch import flow for Home / Library.
library;

import 'dart:async';

import 'package:cross_file/cross_file.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/routing/player_navigation.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/data/files/media_resolver.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/library/application/library_repository_provider.dart';
import 'package:enjoy_player/features/library/presentation/import_failure_dialog.dart';
import 'package:enjoy_player/features/library/presentation/widgets/content_language_picker.dart';
import 'package:enjoy_player/features/sample/application/starter_sample_launcher.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

typedef MediaFilesPick = Future<List<({String path, String name})>> Function();

const Duration _kDefaultPerFileImportTimeout = Duration(minutes: 2);

final Expando<Map<String, _TrackedLocalImport>> _activeLocalImports =
    Expando<Map<String, _TrackedLocalImport>>('activeLocalImports');

class _TrackedLocalImport {
  _TrackedLocalImport(this.future) {
    unawaited(
      future.then<void>(
        (id) {
          completedId = id;
          settled = true;
        },
        onError: (Object _, StackTrace _) {
          settled = true;
        },
      ),
    );
  }

  final Future<String> future;
  String? completedId;
  bool settled = false;
}

String _localImportKey(String userId, String path, String contentLanguage) =>
    '$userId\u0000$path\u0000$contentLanguage';

typedef _BatchProgressState = ({
  int current,
  int total,
  String currentName,
  bool cancelling,
});

Future<List<({String path, String name})>> _pickLocalMediaFiles() async {
  final picks = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: kFilePickerLocalImportExtensions,
  );
  return [
    for (final pick in picks)
      if (pick.path != null) (path: pick.path!, name: pick.name),
  ];
}

Future<void> _importLocalMediaBatch(
  BuildContext context,
  WidgetRef ref, {
  required List<({String path, String name})> files,
  required String contentLanguage,
  VoidCallback? onChooseSubtitle,
  VoidCallback? onTrySample,
  Duration? perFileTimeout,
  Map<String, _TrackedLocalImport>? retryPending,
}) async {
  final auth = ref.read(authCtrlProvider).value;
  if (auth is! AuthSignedIn) return;
  final repository = ref.read(mediaLibraryRepositoryProvider);
  final l10n = AppLocalizations.of(context)!;
  final timeout = perFileTimeout ?? _kDefaultPerFileImportTimeout;
  final active = _activeLocalImports[repository] ??=
      <String, _TrackedLocalImport>{};

  final importedIds = <String>[];
  final pendingFiles = <({String path, String name})>[];
  for (final file in files) {
    final key = _localImportKey(auth.profile.id, file.path, contentLanguage);
    final completedId = retryPending?[key]?.completedId;
    if (completedId != null) {
      importedIds.add(completedId);
    } else {
      pendingFiles.add(file);
    }
  }

  if (pendingFiles.isEmpty) {
    if (!context.mounted) return;
    if (importedIds.length == 1) {
      openPlayerRoute(context, importedIds.first);
      return;
    }
    AppNotice.success(context, l10n.importBatchSuccess(importedIds.length));
    return;
  }

  final rootNav = Navigator.of(context, rootNavigator: true);
  final progress = ValueNotifier<_BatchProgressState>((
    current: importedIds.length + 1,
    total: files.length,
    currentName: pendingFiles.first.name,
    cancelling: false,
  ));
  final failedFiles = <({String path, String name})>[];
  final nextRetryPending = <String, _TrackedLocalImport>{};
  Object? lastError;
  var cancelled = false;
  var dialogOpen = true;

  void requestCancel() {
    if (cancelled) return;
    cancelled = true;
    if (dialogOpen) {
      final cur = progress.value;
      progress.value = (
        current: cur.current,
        total: cur.total,
        currentName: cur.currentName,
        cancelling: true,
      );
    }
  }

  unawaited(
    showEnjoyDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: _BatchImportProgressDialog(
          progress: progress,
          l10n: l10n,
          onCancel: requestCancel,
        ),
      ),
    ).whenComplete(() {
      dialogOpen = false;
      progress.dispose();
    }),
  );
  await WidgetsBinding.instance.endOfFrame;

  try {
    final completedBeforeLoop = importedIds.length;
    for (var i = 0; i < pendingFiles.length; i++) {
      if (cancelled) break;
      final file = pendingFiles[i];
      if (dialogOpen) {
        progress.value = (
          current: completedBeforeLoop + i + 1,
          total: files.length,
          currentName: file.name,
          cancelling: cancelled,
        );
      }
      final key = _localImportKey(auth.profile.id, file.path, contentLanguage);
      final existing = retryPending?[key] ?? active[key];
      if (existing != null && existing.completedId != null) {
        importedIds.add(existing.completedId!);
        continue;
      }
      final _TrackedLocalImport tracked;
      if (existing != null && !existing.settled) {
        tracked = existing;
      } else {
        tracked = _TrackedLocalImport(
          repository.importMedia(
            XFile(file.path, name: file.name),
            signedInUserId: auth.profile.id,
            contentLanguage: contentLanguage,
          ),
        );
        active[key] = tracked;
        unawaited(
          tracked.future.then<void>(
            (_) {
              if (identical(active[key], tracked)) active.remove(key);
            },
            onError: (Object _, StackTrace _) {
              if (identical(active[key], tracked)) active.remove(key);
            },
          ),
        );
      }
      try {
        final id = await tracked.future.timeout(timeout);
        importedIds.add(id);
      } on Object catch (error) {
        lastError = error;
        failedFiles.add(file);
        if (!tracked.settled || tracked.completedId != null) {
          nextRetryPending[key] = tracked;
        }
      }
    }
  } finally {
    if (dialogOpen && rootNav.mounted) {
      await WidgetsBinding.instance.endOfFrame;
      if (dialogOpen && rootNav.mounted && rootNav.canPop()) {
        rootNav.pop();
      }
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  if (failedFiles.isNotEmpty && nextRetryPending.isNotEmpty) {
    final stillFailed = <({String path, String name})>[];
    for (final file in failedFiles) {
      final key = _localImportKey(auth.profile.id, file.path, contentLanguage);
      final completedId = nextRetryPending[key]?.completedId;
      if (completedId != null) {
        importedIds.add(completedId);
        nextRetryPending.remove(key);
      } else {
        stillFailed.add(file);
      }
    }
    failedFiles
      ..clear()
      ..addAll(stillFailed);
  }

  if (!context.mounted) return;
  if (cancelled) {
    if (importedIds.isNotEmpty) {
      AppNotice.info(
        context,
        l10n.importBatchCancelled(importedIds.length, files.length),
      );
    }
    return;
  }

  if (failedFiles.isNotEmpty) {
    final failureMessage = importedIds.isNotEmpty
        ? l10n.importBatchPartialFailure(
            importedIds.length,
            files.length,
            failedFiles.length,
          )
        : lastError is UnsupportedImportFileFailure
        ? l10n.importUnsupportedFileType
        : lastError is AppFailure
        ? lastError.message
        : l10n.importMediaFailed;
    final action = await showImportFailureDialog(
      context,
      message: failureMessage,
      showChooseSubtitle: onChooseSubtitle != null,
    );
    if (!context.mounted) return;
    switch (action) {
      case ImportFailureAction.retry:
        await _importLocalMediaBatch(
          context,
          ref,
          files: failedFiles,
          contentLanguage: contentLanguage,
          onChooseSubtitle: onChooseSubtitle,
          onTrySample: onTrySample,
          perFileTimeout: perFileTimeout,
          retryPending: nextRetryPending,
        );
      case ImportFailureAction.chooseSubtitle:
        onChooseSubtitle?.call();
      case ImportFailureAction.trySample:
        if (onTrySample != null) {
          onTrySample();
        } else {
          context.go(kStarterSampleLaunchPath);
        }
      case null:
        break;
    }
    return;
  }

  if (importedIds.length == 1) {
    openPlayerRoute(context, importedIds.first);
    return;
  }
  AppNotice.success(context, l10n.importBatchSuccess(importedIds.length));
}

class _BatchImportProgressDialog extends StatelessWidget {
  const _BatchImportProgressDialog({
    required this.progress,
    required this.l10n,
    required this.onCancel,
  });

  final ValueListenable<_BatchProgressState> progress;
  final AppLocalizations l10n;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    return ValueListenableBuilder<_BatchProgressState>(
      valueListenable: progress,
      builder: (context, state, _) {
        final isBatch = state.total > 1;
        final fraction = (state.current / state.total).clamp(0.0, 1.0);
        final label = state.cancelling
            ? l10n.importBatchCancelling
            : (isBatch
                  ? l10n.importBatchProgress(state.current, state.total)
                  : l10n.importingMedia);

        return AlertDialog(
          content: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: t.modalMaxWidth),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const LoadingIcon(size: 22, strokeWidth: 2.5),
                    SizedBox(width: t.space12),
                    Expanded(
                      child: Text(
                        label,
                        style: tt.bodyMedium?.copyWith(
                          color: t.ink,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    if (isBatch) ...[
                      SizedBox(width: t.space8),
                      Text(
                        '${state.current}/${state.total}',
                        key: const ValueKey('import-batch-counter'),
                        style: enjoyMonoStyle(
                          context,
                          size: 12,
                          weight: FontWeight.w600,
                          color: t.ink2,
                        ),
                      ),
                    ],
                  ],
                ),
                if (isBatch) ...[
                  SizedBox(height: t.space12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(t.radiusFull),
                    child: Container(
                      key: const ValueKey('import-batch-progress-track'),
                      height: 6,
                      color: t.sunk,
                      alignment: AlignmentDirectional.centerStart,
                      child: FractionallySizedBox(
                        key: const ValueKey('import-batch-progress-fill'),
                        widthFactor: fraction,
                        heightFactor: 1,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: t.brandInk,
                            borderRadius: BorderRadius.circular(t.radiusFull),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (state.currentName.isNotEmpty) ...[
                    SizedBox(height: t.space8),
                    Text(
                      state.currentName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.bodySmall?.copyWith(color: t.ink3),
                    ),
                  ],
                ],
              ],
            ),
          ),
          actions: [
            EnjoyButton.ghost(
              size: EnjoyButtonSize.small,
              onPressed: state.cancelling ? null : onCancel,
              child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
            ),
          ],
        );
      },
    );
  }
}

Future<void> importMediaFromPicker(
  BuildContext context,
  WidgetRef ref, {
  MediaFilesPick pickFiles = _pickLocalMediaFiles,
  VoidCallback? onChooseSubtitle,
  VoidCallback? onTrySample,
  @visibleForTesting Duration? perFileTimeout,
}) async {
  final files = await pickFiles();
  if (files.isEmpty || !context.mounted) return;

  final contentLanguage = await showContentLanguagePicker(
    context: context,
    ref: ref,
  );
  if (contentLanguage == null || !context.mounted) return;

  await _importLocalMediaBatch(
    context,
    ref,
    files: files,
    contentLanguage: contentLanguage,
    onChooseSubtitle: onChooseSubtitle,
    onTrySample: onTrySample,
    perFileTimeout: perFileTimeout,
  );
}
