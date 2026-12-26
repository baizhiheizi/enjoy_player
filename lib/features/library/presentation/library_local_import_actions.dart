/// Local file picker and batch import flow for Home / Library.
library;

import 'dart:async';

import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/core/routing/player_navigation.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/data/files/media_resolver.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/library/application/library_repository_provider.dart';
import 'package:enjoy_player/features/library/presentation/import_failure_dialog.dart';
import 'package:enjoy_player/features/library/presentation/widgets/content_language_picker.dart';
import 'package:enjoy_player/features/sample/application/starter_sample_launcher.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

typedef MediaFilesPick = Future<List<({String path, String name})>> Function();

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
}) async {
  final auth = ref.read(authCtrlProvider).valueOrNull;
  if (auth is! AuthSignedIn) return;
  final repository = ref.read(mediaLibraryRepositoryProvider);
  final l10n = AppLocalizations.of(context)!;

  final rootNav = Navigator.of(context, rootNavigator: true);
  final progressLabel = ValueNotifier<String>(
    files.length == 1
        ? l10n.importingMedia
        : l10n.importBatchProgress(1, files.length),
  );
  final importedIds = <String>[];
  final failedFiles = <({String path, String name})>[];
  Object? lastError;
  var dialogOpen = true;

  unawaited(
    showEnjoyDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: ValueListenableBuilder<String>(
            valueListenable: progressLabel,
            builder: (_, label, _) => Row(
              children: [
                const LoadingIcon(size: 24, strokeWidth: 2.5),
                SizedBox(width: EnjoyThemeTokens.of(dialogContext).space20),
                Expanded(child: Text(label)),
              ],
            ),
          ),
        ),
      ),
    ).whenComplete(() {
      dialogOpen = false;
      progressLabel.dispose();
    }),
  );
  await WidgetsBinding.instance.endOfFrame;

  try {
    for (var i = 0; i < files.length; i++) {
      final file = files[i];
      if (files.length > 1 && dialogOpen) {
        progressLabel.value = l10n.importBatchProgress(i + 1, files.length);
      }
      try {
        final id = await repository.importMedia(
          XFile(file.path, name: file.name),
          signedInUserId: auth.profile.id,
          contentLanguage: contentLanguage,
        );
        importedIds.add(id);
      } on Object catch (error) {
        lastError = error;
        failedFiles.add(file);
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

  if (!context.mounted) return;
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

Future<void> importMediaFromPicker(
  BuildContext context,
  WidgetRef ref, {
  MediaFilesPick pickFiles = _pickLocalMediaFiles,
  VoidCallback? onChooseSubtitle,
  VoidCallback? onTrySample,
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
  );
}
