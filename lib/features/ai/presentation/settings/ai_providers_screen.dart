import 'package:enjoy_player/core/layout/enjoy_page_kind.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_page.dart';
import 'package:enjoy_player/features/ai/application/ai_modality_config_controller.dart';
import 'package:enjoy_player/features/ai/domain/modality_kind.dart';
import 'package:enjoy_player/features/ai/presentation/settings/widgets/modality_provider_card.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class AiProvidersScreen extends ConsumerWidget {
  const AiProvidersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final configs = ref.watch(aiModalityConfigCtrlProvider);

    return EnjoyPage(
      kind: EnjoyPageKind.hub,
      title: l10n.settingsAiProvidersTitle,
      showBack: true,
      body: (context, metrics) {
        final cardWidth = metrics.paneWidth - metrics.horizontalInset * 2;
        return ListView(
          padding: metrics.padding(top: t.space16, bottom: t.space32),
          children: [
            Text(
              l10n.settingsAiProvidersSubtitle,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            SizedBox(height: t.space16),
            _PrivacyCallout(
              entries: [
                (EnjoyIcons.shield, l10n.settingsAiProvidersPrivacyNotice),
                (EnjoyIcons.cloud, l10n.settingsAiProvidersCraftCloudNotice),
              ],
            ),
            SizedBox(height: t.space20),
            ModalityProviderCard(
              modality: ModalityKind.llm,
              title: l10n.settingsAiProvidersModalityLlm,
              subtitle: l10n.settingsAiProvidersModalityLlmHint,
              config: configs.llm,
              paneWidth: cardWidth,
            ),
            SizedBox(height: t.space12),
            ModalityProviderCard(
              modality: ModalityKind.asr,
              title: l10n.settingsAiProvidersModalityAsr,
              subtitle: l10n.settingsAiProvidersModalityAsrHint,
              config: configs.asr,
              paneWidth: cardWidth,
            ),
            SizedBox(height: t.space12),
            ModalityProviderCard(
              modality: ModalityKind.tts,
              title: l10n.settingsAiProvidersModalityTts,
              subtitle: l10n.settingsAiProvidersModalityTtsHint,
              config: configs.tts,
              paneWidth: cardWidth,
            ),
            SizedBox(height: t.space12),
            ModalityProviderCard(
              modality: ModalityKind.assessment,
              title: l10n.settingsAiProvidersModalityAssessment,
              subtitle: l10n.settingsAiProvidersModalityAssessmentHint,
              config: configs.assessment,
              paneWidth: cardWidth,
            ),
          ],
        );
      },
    );
  }
}

class _PrivacyCallout extends StatelessWidget {
  const _PrivacyCallout({required this.entries});

  final List<(IconData, String)> entries;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: t.originalSoft,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(t.radiusTile),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < entries.length; i++) ...[
              if (i > 0) ...[
                SizedBox(height: t.space8 + 2),
                Divider(
                  height: 1,
                  thickness: 1,
                  color: t.originalInk.withValues(alpha: 0.14),
                ),
                SizedBox(height: t.space8 + 2),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(entries[i].$1, color: t.originalInk, size: 17),
                  ),
                  SizedBox(width: t.space12),
                  Expanded(
                    child: Text(
                      entries[i].$2,
                      style: tt.bodySmall?.copyWith(
                        fontSize: 13,
                        color: t.originalInk,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
