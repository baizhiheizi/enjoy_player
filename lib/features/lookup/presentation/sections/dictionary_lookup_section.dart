library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/features/ai/application/ai_result_cache.dart';
import 'package:enjoy_player/features/ai/domain/ai_kind.dart';
import 'package:enjoy_player/features/ai/domain/models/dictionary_result.dart';
import 'package:enjoy_player/features/ai/presentation/widgets/dictionary_senses_view.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/auth_required_callout.dart';
import 'package:enjoy_player/features/lookup/application/lookup_credits_exhausted_provider.dart';
import 'package:enjoy_player/features/lookup/application/lookup_section_providers.dart';
import 'package:enjoy_player/features/lookup/domain/lookup_request.dart';
import 'package:enjoy_player/features/lookup/presentation/lookup_section_refresh.dart';
import 'package:enjoy_player/features/lookup/presentation/widgets/lookup_ai_section_card.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class DictionaryLookupSection extends ConsumerWidget {
  const DictionaryLookupSection({required this.request, super.key});

  final LookupRequest request;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final params = LookupDictionaryParams(
      text: request.selectedText,
      sourceLanguage: request.sourceLanguage,
      targetLanguage: request.targetLanguage,
    );

    void forceRefresh() {
      forceRefreshLookupSection<DictionaryResult>(
        ref: ref,
        cache: ref.read(aiDictionaryCacheProvider),
        kind: AiKind.dictionary,
        key: lookupDictionaryCacheKey(params),
        invalidateProvider: () =>
            ref.invalidate(lookupSheetDictionaryProvider(params)),
      );
    }

    return LookupAiSectionCard<DictionaryResult>(
      title: l10n.lookupSectionDictionary,
      initiallyExpanded: false,
      leading: const Icon(EnjoyIcons.book),
      surface: AuthRequiredSurface.lookupDictionary,
      section: LookupSectionId.dictionary,
      provider: lookupSheetDictionaryProvider(params),
      peekInitialData: () => ref
          .read(aiDictionaryCacheProvider)
          .peek(kind: AiKind.dictionary, key: lookupDictionaryCacheKey(params)),
      onRetry: forceRefresh,
      bodyBuilder: (context, d, async) => _DictionaryBody(d: d, l10n: l10n),
    );
  }
}

class _DictionaryBody extends StatelessWidget {
  const _DictionaryBody({required this.d, required this.l10n});

  final DictionaryResult d;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final t = EnjoyThemeTokens.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SelectableText(
          d.word,
          style: tt.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: t.ink,
            letterSpacing: enjoyLetterSpacing(context, -0.2),
          ),
        ),
        SizedBox(height: t.space12),
        DictionarySensesView(result: d, lemmaLabel: l10n.lookupLemma),
      ],
    );
  }
}
