library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/lookup_markdown_style.dart';
import 'package:enjoy_player/features/ai/application/ai_result_cache.dart';
import 'package:enjoy_player/features/ai/domain/ai_kind.dart';
import 'package:enjoy_player/features/ai/domain/models/contextual_translation_result.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/auth_required_callout.dart';
import 'package:enjoy_player/features/lookup/application/lookup_credits_exhausted_provider.dart';
import 'package:enjoy_player/features/lookup/application/lookup_section_providers.dart';
import 'package:enjoy_player/features/lookup/presentation/lookup_section_refresh.dart';
import 'package:enjoy_player/features/lookup/domain/lookup_request.dart';
import 'package:enjoy_player/features/lookup/presentation/widgets/lookup_ai_section_card.dart';
import 'package:enjoy_player/features/lookup/presentation/widgets/lookup_refresh_icon_button.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class ContextualTranslationLookupSection extends ConsumerWidget {
  const ContextualTranslationLookupSection({required this.request, super.key});

  final LookupRequest request;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final params = LookupContextualParams(
      text: request.selectedText,
      sourceLanguage: request.sourceLanguage,
      targetLanguage: request.targetLanguage,
      context: request.contextualContext,
    );
    final theme = Theme.of(context);
    final t = EnjoyThemeTokens.of(context);
    final mdStyle = buildLookupMarkdownStyleSheet(context, t);

    final provider = lookupSheetContextualProvider(params);
    final key = lookupContextualTranslationCacheKey(params);
    void refresh() => forceRefreshLookupSection(
      ref: ref,
      cache: ref.read(aiContextualTranslationCacheProvider),
      kind: AiKind.contextualTranslation,
      key: key,
      invalidateProvider: () => ref.invalidate(provider),
    );
    return LookupAiSectionCard<ContextualTranslationResult>(
      title: l10n.lookupSectionContextualTranslation,
      initiallyExpanded: false,
      leading: const Icon(EnjoyIcons.article),
      surface: AuthRequiredSurface.lookupContextual,
      section: LookupSectionId.contextualTranslation,
      provider: provider,
      peekInitialData: () => ref
          .read(aiContextualTranslationCacheProvider)
          .peek(kind: AiKind.contextualTranslation, key: key),
      onRetry: refresh,
      bodyBuilder: (context, d, async) => Stack(
        children: [
          Padding(
            padding: EdgeInsetsDirectional.only(end: t.space40),
            child: d.translatedText.trim().isEmpty
                ? Text(l10n.lookupEmpty, style: theme.textTheme.bodyMedium)
                : MarkdownBody(
                    data: d.translatedText,
                    selectable: true,
                    styleSheet: mdStyle,
                  ),
          ),
          PositionedDirectional(
            top: 0,
            end: 0,
            child: LookupRefreshIconButton(
              key: ObjectKey(async),
              l10n: l10n,
              isRetrying: async.isRefreshing,
              onRetry: refresh,
            ),
          ),
        ],
      ),
    );
  }
}
