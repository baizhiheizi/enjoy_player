/// Home hero: resume the last practiced item (the `Home` board's Continue
/// practicing card). The cover carries the resume progress; the text column
/// quotes the line playback resumes at.
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/routing/player_navigation.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/media_card.dart';
import 'package:enjoy_player/domain/subtitle/transcript_cue_lookup.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/library/domain/media.dart';
import 'package:enjoy_player/features/library/domain/media_thumbnail.dart';
import 'package:enjoy_player/features/library/domain/practice_resume.dart';
import 'package:enjoy_player/features/player/application/local_thumbnail_provider.dart';
import 'package:enjoy_player/features/player/application/youtube_warm.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_markup.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const double _kDefaultCoverWidth = 260;
const double _kMinCoverWidth = 200;
const double _kMaxCoverWidth = 300;
const double _kCoverShare = 0.42;
const double _kCoverMinHeight = 230;

/// For cues in start order, returns the last started cue, the first cue
/// before playback reaches it, or null for an empty track.
int? resumeLineIndex(List<TranscriptLine> lines, int positionMs) {
  if (lines.isEmpty) return null;
  final index = transcriptActiveIndex(lines, positionMs / 1000);
  return index < 0 ? 0 : index;
}

class ContinuePracticeCard extends ConsumerWidget {
  const ContinuePracticeCard({
    super.key,
    required this.resume,
    this.stacked = false,
    this.availableWidth,
  });

  final PracticeResume resume;

  /// Cover above the text (phones) instead of beside it.
  final bool stacked;

  /// Available width for sizing the horizontal cover proportionally.
  final double? availableWidth;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final media = resume.media;
    final lines =
        ref.watch(transcriptLinesForMediaProvider(media.id)).value ??
        const <TranscriptLine>[];
    final lineIndex = resumeLineIndex(lines, resume.positionMs);
    final progress = resume.progress;
    final coverWidth = availableWidth != null
        ? (availableWidth! * _kCoverShare).clamp(
            _kMinCoverWidth,
            _kMaxCoverWidth,
          )
        : _kDefaultCoverWidth;
    final meta = [
      media.kind == MediaKind.video
          ? l10n.miniPlayerMediaVideo
          : l10n.miniPlayerMediaAudio,
      if (lineIndex != null) l10n.homeContinueLine(lineIndex + 1, lines.length),
      if (resume.echoActive) l10n.homeContinueEchoOn,
      if (progress != null) '${(progress * 100).round()}%',
    ].join(' · ');
    final quote = lineIndex == null
        ? null
        : transcriptPlainForSelection(lines[lineIndex].text);

    void open() {
      warmYoutubeSurfaceIfNeeded(ref, provider: media.provider);
      openPlayerRoute(context, media.id);
    }

    final details = Padding(
      padding: EdgeInsets.all(stacked ? t.space16 : t.space20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: stacked ? MainAxisSize.min : MainAxisSize.max,
        children: [
          EnjoyOverline(l10n.homeContinuePracticing, color: t.brandInk),
          const SizedBox(height: 10),
          Text(
            media.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: tt.titleLarge?.copyWith(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              letterSpacing: enjoyLetterSpacing(context, -0.18),
              color: t.ink,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            meta,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tt.bodySmall?.copyWith(fontSize: 13, color: t.ink3),
          ),
          if (quote != null && quote.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              '“$quote”',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: enjoyDisplayStyle(
                context,
                size: 19,
                color: t.ink2,
                height: 1.45,
              ).copyWith(fontWeight: FontWeight.w400),
            ),
          ],
          if (stacked) const SizedBox(height: 16) else const Spacer(),
          const SizedBox(height: 6),
          EnjoyButton.secondary(
            icon: EnjoyIcons.play,
            onPressed: open,
            child: Text(l10n.homeContinueAction),
          ),
        ],
      ),
    );

    return Semantics(
      container: true,
      label: l10n.homeContinueOpenSemantics(media.title),
      child: EnjoyPressable(
        onTap: open,
        borderRadius: BorderRadius.circular(t.radiusCardLarge),
        showHoverWash: false,
        pressedScale: 0.99,
        child: DecoratedBox(
          decoration: enjoyCardDecoration(context, radius: t.radiusCardLarge),
          child: ClipRSuperellipse(
            borderRadius: BorderRadius.circular(t.radiusCardLarge),
            child: stacked
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AspectRatio(
                        aspectRatio: 16 / 9,
                        child: _ContinueCover(resume: resume),
                      ),
                      details,
                    ],
                  )
                : IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(
                            minHeight: _kCoverMinHeight,
                          ),
                          child: SizedBox(
                            width: coverWidth,
                            child: _ContinueCover(
                              resume: resume,
                              width: coverWidth,
                            ),
                          ),
                        ),
                        Expanded(child: details),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _ContinueCover extends ConsumerWidget {
  const _ContinueCover({required this.resume, this.width});

  final PracticeResume resume;
  final double? width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final media = resume.media;
    final cs = Theme.of(context).colorScheme;
    final thumb = ref
        .watch(localThumbnailFileProvider(localThumbnailPathForMedia(media)))
        .value;
    final progress = resume.progress ?? 0;
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: MediaCardThumbnail(
              width: width,
              file: thumb,
              networkUrl: networkThumbnailForMedia(media),
              coverSeed: media.coverSeed,
              isVideo: media.kind == MediaKind.video,
              cs: cs,
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                key: const ValueKey<String>('continue-cover-scrim'),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.35, 1.0],
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.44),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const Center(child: MediaCardPlayGlyph(size: 58)),
          PositionedDirectional(
            start: 0,
            end: 0,
            bottom: 0,
            height: 4,
            child: ColoredBox(
              color: Colors.white.withValues(alpha: 0.22),
              child: FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: progress,
                child: const ColoredBox(color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
