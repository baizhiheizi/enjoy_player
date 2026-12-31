/// In-tree practice panel for clip play and echo reading (not a navigator modal).
///
/// Clip mode claims the permanent RootShell [PlayerSurfaceHost] target; Echo
/// is recorder-only and never attaches a video surface.
library;

import 'dart:async';

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_drag_handle.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_review_media.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_review_session.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_review_practice.dart';
import 'package:enjoy_player/features/vocabulary/presentation/widgets/vocabulary_practice_clip_body.dart';
import 'package:enjoy_player/features/vocabulary/presentation/widgets/vocabulary_practice_echo_body.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Modal-looking practice chrome stacked over the flashcard (same route).
class VocabularyPracticeOverlay extends ConsumerWidget {
  const VocabularyPracticeOverlay({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(vocabularyReviewSessionProvider);
    if (!session.practiceSheetOpen) return const SizedBox.shrink();

    final t = EnjoyThemeTokens.of(context);
    final wide = MediaQuery.sizeOf(context).width >= t.breakpointCompact;
    final duration = enjoyMotionDuration(context, t.motionStandard);

    return Stack(
      fit: StackFit.expand,
      children: [
        ModalBarrier(
          dismissible: true,
          color: enjoyModalBarrierColor(context),
          onDismiss: () {
            unawaited(
              ref
                  .read(vocabularyReviewSessionProvider.notifier)
                  .clearPractice(),
            );
          },
        ),
        Align(
          alignment: wide ? Alignment.center : Alignment.bottomCenter,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: 1),
            duration: duration,
            curve: EnjoyThemeTokens.emphasized,
            builder: (context, progress, child) {
              return Opacity(
                opacity: progress,
                child: Transform.translate(
                  offset: Offset(0, (1 - progress) * (wide ? 12 : 28)),
                  child: child,
                ),
              );
            },
            child: Material(
              color: Colors.transparent,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: wide ? t.modalMaxWidthLarge : double.infinity,
                  maxHeight: MediaQuery.sizeOf(context).height * 0.85,
                ),
                child: Padding(
                  padding: wide ? EdgeInsets.all(t.space24) : EdgeInsets.zero,
                  child: const VocabularyPracticeSheet(),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class VocabularyPracticeSheet extends ConsumerWidget {
  const VocabularyPracticeSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final session = ref.watch(vocabularyReviewSessionProvider);
    final mode = session.practiceMode;
    final item = session.currentItem;
    final ctx = session.currentPrimaryContext;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final wide = MediaQuery.sizeOf(context).width >= t.breakpointCompact;

    final title = mode == ReviewPracticeMode.echo
        ? l10n.vocabularyEchoReading
        : l10n.vocabularyPlaySegment;

    Widget body;
    if (ctx == null ||
        item == null ||
        !vocabularyContextSupportsMediaActions(ctx) ||
        mode == ReviewPracticeMode.none) {
      body = Padding(
        padding: EdgeInsets.all(t.space16),
        child: Text(
          l10n.vocabularyMediaUnavailable,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: t.ink2),
        ),
      );
    } else if (mode == ReviewPracticeMode.echo) {
      body = VocabularyPracticeEchoBody(
        contextItem: ctx,
        language: item.language,
        word: item.word,
      );
    } else {
      final window = mediaLocatorWindow(ctx.locator!);
      body = VocabularyPracticeClipBody(
        startSec: window.startSec,
        endSec: window.endSec,
      );
    }

    final borderRadius = wide
        ? BorderRadius.circular(t.radiusDialog)
        : BorderRadius.vertical(top: Radius.circular(t.radiusSheet));

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: t.raised,
        shape: RoundedSuperellipseBorder(
          borderRadius: borderRadius,
          side: wide ? BorderSide(color: t.line) : BorderSide.none,
        ),
        shadows: wide ? t.shadowFloat : const [],
      ),
      child: ClipRSuperellipse(
        borderRadius: borderRadius,
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!wide) const PaddedSheetDragHandle(),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    t.space20,
                    wide ? t.space16 : t.space4,
                    t.space12,
                    t.space12,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                fontWeight: FontWeight.w600,
                                letterSpacing: enjoyLetterSpacing(
                                  context,
                                  -0.2,
                                ),
                                color: t.ink,
                              ),
                        ),
                      ),
                      EnjoyIconButton(
                        icon: EnjoyIcons.close,
                        variant: EnjoyButtonVariant.ghost,
                        size: wide ? 36 : t.iconButtonSizePhone,
                        tooltip: l10n.vocabularyPracticeDismiss,
                        onPressed: () {
                          unawaited(
                            ref
                                .read(vocabularyReviewSessionProvider.notifier)
                                .clearPractice(),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, thickness: 1, color: t.line),
                Flexible(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(t.space20),
                    child: body,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
