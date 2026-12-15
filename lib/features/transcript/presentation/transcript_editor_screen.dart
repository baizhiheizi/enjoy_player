/// Full-page transcript editor: line text plus start / duration timing per
/// cue, saved through the transcript repository's timeline replacement so the
/// player's transcript views update from their existing watches.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/layout/enjoy_page_kind.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_page.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/transcript/application/transcript_repository_provider.dart';
import 'package:enjoy_player/features/transcript/domain/transcript_line_editing.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_editor_line_card.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

final _log = logNamed('TranscriptEditor');

class TranscriptEditorScreen extends ConsumerStatefulWidget {
  const TranscriptEditorScreen({required this.mediaId, super.key});

  final String mediaId;

  @override
  ConsumerState<TranscriptEditorScreen> createState() =>
      _TranscriptEditorScreenState();
}

class _TranscriptEditorScreenState
    extends ConsumerState<TranscriptEditorScreen> {
  String? _transcriptId;
  List<TranscriptEditorCueDraft>? _edits;
  bool _rowMissing = false;
  bool _failed = false;
  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  void _markDirty() => _dirty = true;

  Future<void> _load() async {
    try {
      final repo = ref.read(transcriptRepositoryProvider);
      final row = await _resolveRow(repo);
      if (!mounted) return;
      if (row == null) {
        setState(() {
          _edits = const [];
          _rowMissing = true;
        });
        return;
      }
      final lines = await repo.linesForRowPreloaded(row);
      if (!mounted) return;
      setState(() {
        _transcriptId = row.id;
        _edits = [
          for (final line in lines)
            TranscriptEditorCueDraft(
              line: line,
              text: line.text,
              start: formatTranscriptTimingMs(line.startMs),
              duration: formatTranscriptTimingMs(line.durationMs),
            ),
        ];
      });
    } on Object catch (error) {
      _log.warning('transcript editor load failed: $error');
      if (!mounted) return;
      setState(() {
        _edits = const [];
        _failed = true;
      });
    }
  }

  Future<TranscriptRow?> _resolveRow(TranscriptRepository repo) async {
    final primary = await repo.primaryTranscriptRowForMedia(widget.mediaId);
    if (primary != null) return primary;
    final rows = await repo.transcriptRowsForMedia(widget.mediaId);
    return rows.isEmpty ? null : rows.first;
  }

  Future<void> _leave() async {
    if (!_dirty) {
      Navigator.of(context).pop();
      return;
    }
    final l10n = AppLocalizations.of(context)!;
    final discard = await showEnjoyConfirmDialog(
      context: context,
      title: l10n.transcriptEditorDiscardTitle,
      message: l10n.transcriptEditorDiscardMessage,
      confirmLabel: l10n.transcriptEditorDiscardConfirm,
      destructive: true,
    );
    if (discard == true && mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _save() async {
    final edits = _edits;
    final transcriptId = _transcriptId;
    if (edits == null || transcriptId == null || _saving) return;
    final l10n = AppLocalizations.of(context)!;
    final lines = <TranscriptLine>[];
    for (final edit in edits) {
      final startMs = parseTranscriptTimingMs(edit.start);
      final durationMs = parseTranscriptTimingMs(edit.duration);
      if (startMs == null || durationMs == null) {
        AppNotice.error(context, l10n.transcriptEditorInvalidTiming);
        return;
      }
      lines.add(
        editedTranscriptLine(
          edit.line,
          text: edit.text.trim(),
          startMs: startMs,
          durationMs: durationMs,
        ),
      );
    }
    setState(() => _saving = true);
    var saved = false;
    try {
      saved = await ref
          .read(transcriptRepositoryProvider)
          .replaceTimeline(transcriptId: transcriptId, lines: lines);
    } on Object catch (error) {
      _log.warning('transcript editor save failed: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (!mounted) return;
    if (!saved) {
      AppNotice.error(context, l10n.transcriptEditorSaveFailed);
      return;
    }
    _dirty = false;
    AppNotice.success(context, l10n.transcriptEditorSaved);
    await Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final edits = _edits;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        unawaited(_leave());
      },
      child: EnjoyPage(
        kind: EnjoyPageKind.form,
        title: l10n.transcriptEditorTitle,
        showBack: true,
        onBack: () => unawaited(_leave()),
        actions: [
          TextButton(
            key: const ValueKey('transcript-editor-save'),
            onPressed: _saving || edits == null || edits.isEmpty ? null : _save,
            child: Text(l10n.transcriptEditorSave),
          ),
        ],
        body: (context, metrics) {
          if (edits == null) {
            return const Center(child: LoadingIcon(size: 24));
          }
          if (edits.isEmpty || _failed) {
            return Center(
              child: Padding(
                padding: metrics.padding(),
                child: Text(
                  _failed
                      ? l10n.errorGenericLoadFailed
                      : (_rowMissing
                            ? l10n.transcriptEditorEmpty
                            : l10n.transcriptEditorNoCues),
                  textAlign: TextAlign.center,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: t.ink2),
                ),
              ),
            );
          }
          return ListView.builder(
            padding: metrics.padding(top: t.space16, bottom: t.space32),
            itemCount: edits.length,
            itemBuilder: (context, index) => TranscriptEditorLineCard(
              key: ValueKey('transcript-editor-card-${index + 1}'),
              draft: edits[index],
              index: index + 1,
              saving: _saving,
              onChanged: _markDirty,
            ),
          );
        },
      ),
    );
  }
}
