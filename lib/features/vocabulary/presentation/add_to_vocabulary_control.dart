/// Lookup-sheet control: add / add context / already in / remove vocabulary item.
library;

import 'dart:async';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/platform/mobile_platform.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/features/lookup/domain/lookup_request.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_cta_state.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_normalize.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

final _log = logNamed('Vocabulary');

/// Lookup-sheet control: renders either a compact icon button or a Duet
/// labeled semantic pill (`asPill: true`).
class AddToVocabularyControl extends ConsumerStatefulWidget {
  const AddToVocabularyControl({
    required this.request,
    this.asPill = false,
    this.expand = false,
    super.key,
  });

  final LookupRequest request;
  final bool asPill;
  final bool expand;

  @override
  ConsumerState<AddToVocabularyControl> createState() =>
      _AddToVocabularyControlState();
}

class _AddToVocabularyControlState
    extends ConsumerState<AddToVocabularyControl> {
  VocabularyCtaKind? _kind;
  String? _itemId;
  var _busy = false;
  var _unavailable = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_refreshState());
    });
  }

  @override
  void didUpdateWidget(covariant AddToVocabularyControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.request.selectedText != widget.request.selectedText ||
        oldWidget.request.sourceLanguage != widget.request.sourceLanguage ||
        oldWidget.request.targetLanguage != widget.request.targetLanguage ||
        oldWidget.request.mediaVocabularyContext?.locator !=
            widget.request.mediaVocabularyContext?.locator ||
        oldWidget.request.mediaVocabularyContext?.sourceId !=
            widget.request.mediaVocabularyContext?.sourceId) {
      unawaited(_refreshState());
    }
  }

  Future<void> _refreshState() async {
    final media = widget.request.mediaVocabularyContext;
    if (media == null || normalizeWord(widget.request.selectedText).isEmpty) {
      if (!mounted) return;
      setState(() {
        _unavailable = true;
        _kind = null;
        _itemId = null;
      });
      return;
    }
    try {
      final repo = ref.read(vocabularyRepositoryProvider);
      final resolved = await repo.resolveCtaState(
        word: widget.request.selectedText,
        language: widget.request.sourceLanguage,
        targetLanguage: widget.request.targetLanguage,
        sourceType: media.sourceType,
        sourceId: media.sourceId,
        mediaLocator: media.locator,
      );
      if (!mounted) return;
      setState(() {
        _unavailable = false;
        _kind = resolved.kind;
        _itemId = resolved.item?.id;
      });
    } catch (e, st) {
      _log.warning('resolve CTA state failed', e, st);
      if (!mounted) return;
      setState(() {
        _unavailable = true;
        _kind = null;
        _itemId = null;
      });
    }
  }

  Future<void> _onPrimary() async {
    final l10n = AppLocalizations.of(context)!;
    final media = widget.request.mediaVocabularyContext;
    final kind = _kind;
    if (media == null || kind == null || _busy) return;

    if (kind == VocabularyCtaKind.alreadyInVocabulary) {
      final confirmed = await showEnjoyConfirmDialog(
        context: context,
        title: l10n.vocabularyConfirmDeleteTitle,
        message: l10n.vocabularyConfirmDeleteBody,
        confirmLabel: l10n.vocabularyDelete,
        cancelLabel: l10n.vocabularyCancel,
        destructive: true,
      );
      if (confirmed != true || !mounted) return;
      setState(() => _busy = true);
      try {
        final id = _itemId;
        if (id != null) {
          await ref.read(vocabularyRepositoryProvider).deleteItem(id);
        }
        await _refreshState();
      } catch (e, st) {
        _log.warning('delete vocabulary item failed', e, st);
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }

    setState(() => _busy = true);
    try {
      await ref
          .read(vocabularyRepositoryProvider)
          .addWithContext(
            word: widget.request.selectedText,
            language: widget.request.sourceLanguage,
            targetLanguage: widget.request.targetLanguage,
            text: media.text,
            sourceType: media.sourceType,
            sourceId: media.sourceId,
            mediaLocator: media.locator,
          );
      await _refreshState();
    } catch (e, st) {
      _log.warning('add vocabulary failed', e, st);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _label(AppLocalizations l10n) {
    if (_busy) {
      return _kind == VocabularyCtaKind.alreadyInVocabulary
          ? l10n.vocabularyRemoving
          : l10n.vocabularyAdding;
    }
    return switch (_kind) {
      VocabularyCtaKind.notInBook => l10n.vocabularyAddToVocabulary,
      VocabularyCtaKind.addContext => l10n.vocabularyAddContext,
      VocabularyCtaKind.alreadyInVocabulary =>
        l10n.vocabularyAlreadyInVocabulary,
      null => l10n.vocabularyAddToVocabulary,
    };
  }

  IconData get _icon => switch (_kind) {
    VocabularyCtaKind.alreadyInVocabulary => EnjoyIcons.bookmarkFill,
    VocabularyCtaKind.addContext => EnjoyIcons.bookmarkAdd,
    VocabularyCtaKind.notInBook || null => EnjoyIcons.bookmarkAdd,
  };

  String _pillLabel(AppLocalizations l10n) => switch (_kind) {
    VocabularyCtaKind.alreadyInVocabulary => l10n.craftChunkSavedAction,
    VocabularyCtaKind.addContext => l10n.vocabularyAddContext,
    VocabularyCtaKind.notInBook || null => l10n.craftSaveChunkAction,
  };

  @override
  Widget build(BuildContext context) {
    if (_unavailable) {
      return const SizedBox.shrink();
    }
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final label = _label(l10n);
    final loading = _kind == null;
    final inBook = _kind == VocabularyCtaKind.alreadyInVocabulary;
    final isAddContext = _kind == VocabularyCtaKind.addContext;

    if (widget.asPill) {
      final fg = loading
          ? t.ink3
          : (inBook || isAddContext)
          ? t.brandInk
          : t.ink;
      final bg = (inBook || isAddContext) ? t.brandSoft : t.sunk;
      final border = isAddContext
          ? BorderSide(color: t.brandInk.withValues(alpha: 0.35))
          : BorderSide.none;
      final minHeight = widget.expand || isMobilePlatform
          ? t.iconButtonSizePhone
          : 36.0;
      final radius = BorderRadius.circular(t.radiusControl);
      final icon = _busy
          ? LoadingIcon(size: 16, strokeWidth: 2, color: fg)
          : Icon(_icon, size: 16, color: fg);

      return Tooltip(
        message: label,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: bg,
            shape: RoundedSuperellipseBorder(
              borderRadius: radius,
              side: border,
            ),
          ),
          child: ClipRSuperellipse(
            borderRadius: radius,
            child: EnjoyPressable(
              borderRadius: radius,
              onTap: (_busy || loading) ? null : () => unawaited(_onPrimary()),
              semanticsLabel: label,
              excludeSemantics: true,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: minHeight),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: t.space12,
                    vertical: t.space8 - 2,
                  ),
                  child: Row(
                    mainAxisSize: widget.expand
                        ? MainAxisSize.max
                        : MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      icon,
                      SizedBox(width: t.space8 - 2),
                      Flexible(
                        child: Text(
                          _pillLabel(l10n),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: fg,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (loading) {
      return const SizedBox.shrink();
    }

    final scheme = Theme.of(context).colorScheme;
    final foreground = (inBook || isAddContext)
        ? t.brandInk
        : scheme.onSurfaceVariant;

    return IconButton(
      style: IconButton.styleFrom(
        minimumSize: const Size(44, 44),
        fixedSize: const Size(44, 44),
        foregroundColor: foreground,
      ),
      tooltip: label,
      onPressed: _busy ? null : _onPrimary,
      icon: _busy
          ? LoadingIcon(size: 18, strokeWidth: 2, color: foreground)
          : Icon(_icon, size: 20),
    );
  }
}
