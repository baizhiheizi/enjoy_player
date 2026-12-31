/// Full-page transcript editor: line text plus start / duration timing per
/// cue, saved through the transcript repository's timeline replacement so the
/// player's transcript views update from their existing watches.
library;

import 'dart:async';

import 'package:enjoy_player/core/layout/enjoy_page_kind.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/language_labels.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_page.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/transcript/application/transcript_repository_provider.dart';
import 'package:enjoy_player/features/transcript/domain/transcript_line_editing.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_editor_line_card.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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
  final ScrollController _scrollController = ScrollController();
  final Map<int, GlobalKey> _rowKeys = <int, GlobalKey>{};
  String? _transcriptId;
  String? _trackSubtitle;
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

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _markDirty() {
    if (!_dirty) {
      setState(() => _dirty = true);
    }
  }

  GlobalKey _keyForRow(int index) => _rowKeys.putIfAbsent(index, GlobalKey.new);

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
      final langLabel =
          languageEndonymLabel(row.language) ??
          (row.label.isNotEmpty ? row.label : row.language.toUpperCase());
      setState(() {
        _transcriptId = row.id;
        _trackSubtitle = langLabel;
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

  void _scrollToRow(int index) {
    final ctx = _rowKeys[index]?.currentContext;
    if (ctx != null) {
      unawaited(
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.2,
          duration: EnjoyThemeTokens.of(context).motionMedium,
          curve: Curves.easeOutCubic,
        ),
      );
      return;
    }
    if (!_scrollController.hasClients || _edits == null || _edits!.isEmpty) {
      return;
    }
    final ratio = index / _edits!.length;
    final target = (ratio * _scrollController.position.maxScrollExtent).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    unawaited(
      _scrollController.animateTo(
        target,
        duration: EnjoyThemeTokens.of(context).motionMedium,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  Future<void> _save() async {
    final edits = _edits;
    final transcriptId = _transcriptId;
    if (edits == null || transcriptId == null || _saving || !_dirty) return;
    final l10n = AppLocalizations.of(context)!;
    final lines = <TranscriptLine>[];
    int? firstErrorIndex;
    for (var i = 0; i < edits.length; i++) {
      final edit = edits[i];
      final startMs = parseTranscriptTimingMs(edit.start);
      final durationMs = parseTranscriptTimingMs(edit.duration);
      edit.startError = startMs == null
          ? l10n.transcriptEditorInvalidTiming
          : null;
      edit.durationError = durationMs == null
          ? l10n.transcriptEditorInvalidTiming
          : null;
      if (startMs == null || durationMs == null) {
        firstErrorIndex ??= i;
        continue;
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
    if (firstErrorIndex != null) {
      setState(() {});
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scrollToRow(firstErrorIndex!);
      });
      return;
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
    final canSave = _dirty && !_saving && edits != null && edits.isNotEmpty;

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
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: EnjoyButton.brand(
              key: const ValueKey('transcript-editor-save'),
              size: EnjoyButtonSize.small,
              onPressed: canSave ? _save : null,
              child: _saving
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Builder(
                          builder: (ctx) => LoadingIcon(
                            size: 14,
                            strokeWidth: 2,
                            color: IconTheme.of(ctx).color ?? Colors.white,
                          ),
                        ),
                        SizedBox(width: t.space8),
                        Text(l10n.transcriptEditorSave),
                      ],
                    )
                  : Text(l10n.transcriptEditorSave),
            ),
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
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: t.ink2),
                ),
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_trackSubtitle != null && _trackSubtitle!.isNotEmpty)
                Padding(
                  padding: metrics.padding(top: t.space12, bottom: t.space4),
                  child: Row(
                    children: [
                      Text(
                        _trackSubtitle!,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: t.ink2),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '· ${edits.length}',
                        style: enjoyMonoStyle(context, size: 12, color: t.ink3),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: ListView.builder(
                  controller: _scrollController,
                  padding: metrics.padding(top: t.space12, bottom: t.space32),
                  itemCount: edits.length,
                  itemBuilder: (context, index) => KeyedSubtree(
                    key: _keyForRow(index),
                    child: TranscriptEditorLineCard(
                      key: ValueKey('transcript-editor-card-${index + 1}'),
                      draft: edits[index],
                      index: index + 1,
                      saving: _saving,
                      onChanged: _markDirty,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
