/// Fixed 9:16 branded practice poster layout for export and preview.
library;

import 'package:enjoy_player/core/theme/colors.dart';
import 'package:enjoy_player/core/theme/generative_media_cover.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_logo.dart';
import 'package:enjoy_player/core/utils/time_format.dart';
import 'package:enjoy_player/features/share_poster/domain/practice_poster_data.dart';
import 'package:enjoy_player/features/share_poster/presentation/practice_poster_cover.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

export 'package:enjoy_player/features/share_poster/presentation/practice_poster_cover.dart';

part 'practice_poster_sections.dart';

/// User-visible poster strings (from l10n).
class PracticePosterLabels {
  const PracticePosterLabels({
    required this.tagline,
    required this.takesLabel,
    required this.sentencesLabel,
    required this.spokenLabel,
    required this.qrHint,
  });

  final String tagline;
  final String takesLabel;
  final String sentencesLabel;
  final String spokenLabel;
  final String qrHint;
}

class PracticePosterWidget extends StatelessWidget {
  const PracticePosterWidget({
    super.key,
    required this.data,
    required this.labels,
    this.onCoverReady,
  });

  final PracticePosterData data;
  final PracticePosterLabels labels;
  final VoidCallback? onCoverReady;

  @override
  Widget build(BuildContext context) {
    final accent = generativeAccentForSeed(data.coverSeed);
    final hasQuote = data.quote != null && !data.quote!.isEmpty;

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: SizedBox(
        width: practicePosterLogicalWidth,
        height: practicePosterLogicalHeight,
        child: ColoredBox(
          color: AppColors.brandArtGround,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.brandArtGround,
                  AppColors.gradientEndDark,
                  Color.alphaBlend(
                    accent.withValues(alpha: 0.12),
                    AppColors.brandArtGround,
                  ),
                ],
                stops: const [0.0, 0.72, 1.0],
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 32, 28, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const EnjoyLogo(size: 28),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          labels.tagline.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.white.withValues(alpha: 0.72),
                                letterSpacing: enjoyLetterSpacing(context, 1.0),
                              ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  AspectRatio(
                    aspectRatio: 16 / 9,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        shape: RoundedSuperellipseBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(1),
                        child: ClipRSuperellipse(
                          borderRadius: BorderRadius.circular(13),
                          child: PracticePosterCover(
                            data: data,
                            onCoverReady: onCoverReady,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    data.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      height: 1.28,
                      color: Colors.white,
                    ),
                  ),
                  if (hasQuote) ...[
                    const Spacer(),
                    _PracticePosterQuoteBlock(
                      quote: data.quote!,
                      accent: accent,
                    ),
                    const Spacer(),
                  ] else
                    const Spacer(),
                  Row(
                    children: [
                      Expanded(
                        child: _StatTile(
                          value: '${data.takes}',
                          label: labels.takesLabel,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _StatTile(
                          value: '${data.sentencesPracticed}',
                          label: labels.sentencesLabel,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _StatTile(
                          value: formatPracticeDurationMs(
                            data.spokenDurationMs,
                          ),
                          label: labels.spokenLabel,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Divider(
                    height: 24,
                    thickness: 1,
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                  _PracticePosterFooter(labels: labels),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
