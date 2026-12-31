/// Entry controls for Pronunciation Checkup on Profile (grouped row) and Home.
library;

import 'dart:async';

import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_icon_tile.dart';
import 'package:enjoy_player/core/theme/widgets/settings_row.dart';
import 'package:enjoy_player/features/speech_dna/application/speech_dna_providers.dart';
import 'package:enjoy_player/features/speech_dna/presentation/widgets/speech_dna_score_format.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

const double _kHomeEntryStackBelow = 440;

class SpeechDnaProfileEntryRow extends ConsumerWidget {
  const SpeechDnaProfileEntryRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final overview = ref.watch(speechDnaOverviewProvider).asData?.value;
    final phoneme =
        overview?.activeRound?.targetPhoneme ?? overview?.focus?.phoneme;
    final hasPhoneme = phoneme != null && phoneme.trim().isNotEmpty;

    return SettingsRow(
      key: const ValueKey<String>('profile-speech-dna-entry'),
      leadingIcon: EnjoyIcons.waveform,
      leadingIconTone: EnjoyIconTileTone.original,
      title: l10n.speechDnaEntryTitle,
      subtitle: l10n.speechDnaEntrySubtitle,
      valueBadge: hasPhoneme
          ? Text(
              formatSpeechDnaPhoneme(phoneme),
              style: enjoyIpaStyle(
                context,
                size: 14,
                weight: FontWeight.w600,
                color: t.originalInk,
              ),
            )
          : null,
      onTap: () => unawaited(context.push(kPronunciationRoutePath)),
      responsive: false,
    );
  }
}

class SpeechDnaHomeEntryCard extends ConsumerWidget {
  const SpeechDnaHomeEntryCard({this.bottomSpacing = 16, super.key});

  final double bottomSpacing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overviewAsync = ref.watch(speechDnaOverviewProvider);
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;

    return overviewAsync.when(
      skipLoadingOnReload: true,
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (overview) {
        if (overview == null || !overview.shouldShowHomeEntry) {
          return const SizedBox.shrink();
        }
        final activeRound = overview.activeRound;
        final phoneme = activeRound?.targetPhoneme ?? overview.focus?.phoneme;
        final title = activeRound != null
            ? l10n.speechDnaHomeContinueTitle
            : l10n.speechDnaHomeReadyTitle;
        final subtitle = phoneme != null && phoneme.isNotEmpty
            ? l10n.speechDnaHomeTargetHint(formatSpeechDnaPhoneme(phoneme))
            : l10n.speechDnaEntrySubtitle;

        return Padding(
          padding: EdgeInsets.only(bottom: bottomSpacing),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final stacked = constraints.maxWidth < _kHomeEntryStackBelow;
              final compact = constraints.maxWidth < t.breakpointCompact;
              final copy = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  EnjoyOverline(l10n.speechDnaOverline, color: t.originalInk),
                  const SizedBox(height: 6),
                  Text(
                    title,
                    style: enjoyDisplayStyle(context, size: 20, color: t.ink),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: tt.bodySmall?.copyWith(fontSize: 13, color: t.ink2),
                  ),
                ],
              );
              final action = EnjoyButton.secondary(
                size: stacked ? EnjoyButtonSize.medium : EnjoyButtonSize.small,
                expand: stacked,
                icon: EnjoyIcons.waveform,
                onPressed: () =>
                    unawaited(context.push(kPronunciationRoutePath)),
                child: Text(l10n.speechDnaHomeOpenAction),
              );

              return EnjoyCard(
                key: const ValueKey<String>('home-speech-dna-entry'),
                child: Padding(
                  padding: EdgeInsets.all(compact ? t.space16 : t.space20),
                  child: stacked
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            copy,
                            SizedBox(height: t.space12),
                            action,
                          ],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(child: copy),
                            SizedBox(width: t.space16),
                            action,
                          ],
                        ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
