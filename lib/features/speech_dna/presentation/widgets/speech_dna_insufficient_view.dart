/// Calm insufficient-sample progress view for pronunciation checkups.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_icon_tile.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class SpeechDnaInsufficientView extends StatelessWidget {
  const SpeechDnaInsufficientView({
    required this.currentSamples,
    required this.requiredSamples,
    required this.onContinuePracticing,
    super.key,
  });

  final int currentSamples;
  final int requiredSamples;
  final VoidCallback onContinuePracticing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final target = requiredSamples > 0 ? requiredSamples : 1;
    final clamped = currentSamples.clamp(0, target);
    final progress = clamped / target;

    return EnjoyCard(
      key: const ValueKey<String>('speech-dna-insufficient-view'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const EnjoyIconTile(
              icon: EnjoyIcons.waveform,
              tone: EnjoyIconTileTone.original,
            ),
            const SizedBox(height: 16),
            Text(
              l10n.speechDnaInsufficientTitle,
              style: enjoyDisplayStyle(context, size: 22, color: t.ink),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.speechDnaInsufficientBody,
              style: tt.bodyMedium?.copyWith(color: t.ink2),
            ),
            if (requiredSamples > 0) ...[
              const SizedBox(height: 20),
              ClipRRect(
                borderRadius: BorderRadius.circular(t.radiusFull),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 8,
                  backgroundColor: t.sunk,
                  valueColor: AlwaysStoppedAnimation<Color>(t.original),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.speechDnaInsufficientProgress(
                  currentSamples,
                  requiredSamples,
                ),
                style: enjoyMonoStyle(
                  context,
                  size: 12.5,
                  weight: FontWeight.w600,
                  color: t.ink2,
                ),
              ),
            ],
            const SizedBox(height: 20),
            EnjoyButton.secondary(
              onPressed: onContinuePracticing,
              child: Text(l10n.speechDnaInsufficientBack),
            ),
          ],
        ),
      ),
    );
  }
}
