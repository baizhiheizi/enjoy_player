import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/platform/mobile_platform.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/lookup_markdown_style.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/auth_required_callout.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_review_media.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_source_title.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_explanation_codec.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_flashcard_state.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_text_style.dart';
import 'package:enjoy_player/features/vocabulary/presentation/widgets/flashcard_ai_error_retry.dart';
import 'package:enjoy_player/features/vocabulary/presentation/widgets/flashcard_soft_error.dart';
import 'package:enjoy_player/features/vocabulary/presentation/widgets/vocabulary_context_pager.dart';
import 'package:enjoy_player/features/vocabulary/presentation/widgets/vocabulary_practice_echo_body.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class FlashcardContextTab extends ConsumerWidget {
  const FlashcardContextTab({
    super.key,
    required this.word,
    required this.primaryContext,
    required this.actions,
    required this.fetchState,
    required this.contextState,
  });

  final String word;
  final VocabularyContext? primaryContext;
  final FlashcardActions actions;
  final FlashcardFetchState fetchState;
  final FlashcardContextState contextState;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final theme = Theme.of(context);
    final tt = theme.textTheme;
    final ctx = primaryContext;
    if (ctx == null || ctx.text.isEmpty) {
      return Text(l10n.vocabularyNoContextAvailable);
    }

    final translation = decodeContextualExplanation(ctx.explanation);
    final canMedia = vocabularyContextSupportsMediaActions(ctx);
    final locator = ctx.locator;
    final signedIn = ref.watch(authIsSignedInProvider);
    final manual = ctx.ebookLocator?.isManual ?? false;
    final titleAsync = manual
        ? null
        : ref.watch(vocabularySourceTitleProvider(ctx.sourceId));
    final sourceTitle = manual
        ? l10n.vocabularyManualSource
        : titleAsync?.asData?.value;
    final fallbackBase = tt.bodyLarge ?? DefaultTextStyle.of(context).style;
    final resolvedContextBase =
        tt.bodyLarge?.copyWith(fontSize: 16.5, height: 1.55, color: t.ink) ??
        fallbackBase;
    final resolvedContextHighlight = resolvedContextBase.copyWith(
      fontWeight: FontWeight.w600,
      color: t.ink,
      decoration: TextDecoration.underline,
      decorationColor: t.original.withValues(alpha: 0.6),
      decorationThickness: 2,
    );
    final metaParts = <String>[
      if (titleAsync?.isLoading == true && sourceTitle == null)
        '…'
      else
        sourceTitle ?? l10n.vocabularyUnknownSource,
      if (locator != null)
        l10n.vocabularyLocatorLabel(
          formatVocabularyMmSs(locator.start),
          formatVocabularyDurationSec(locator.duration),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: ShapeDecoration(
            color: t.sunk,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(t.radiusTile),
              side: BorderSide(color: t.line),
            ),
          ),
          child: Padding(
            padding: EdgeInsets.all(t.space16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                VocabularyEchoReadingText(
                  text: ctx.text,
                  word: word,
                  baseStyle: resolvedContextBase,
                  highlightStyle: resolvedContextHighlight,
                ),
                SizedBox(height: t.space12),
                Text(
                  metaParts.join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: tt.bodySmall?.copyWith(
                    fontSize: 12.5,
                    color: t.ink3,
                    height: 1.4,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (canMedia) ...[
                  SizedBox(height: t.space12),
                  Wrap(
                    spacing: t.space8,
                    runSpacing: t.space8,
                    children: [
                      _ContextActionPill(
                        key: const ValueKey('flashcard-play-clip'),
                        tooltip: fetchState.clipPlayInFlight
                            ? l10n.vocabularyFetching
                            : l10n.vocabularyPlaySegment,
                        label: l10n.vocabularyPlaySegment,
                        background: t.originalSoft,
                        foreground: t.originalInk,
                        icon: fetchState.clipPlayInFlight
                            ? LoadingIcon(
                                size: 14,
                                strokeWidth: 2,
                                color: t.originalInk,
                              )
                            : Icon(
                                EnjoyIcons.play,
                                size: 15,
                                color: t.originalInk,
                              ),
                        onTap: (!actions.enabled || fetchState.clipPlayInFlight)
                            ? null
                            : actions.onPlayClip,
                      ),
                      _ContextActionPill(
                        key: const ValueKey('flashcard-echo-reading'),
                        tooltip: l10n.vocabularyEchoReading,
                        label: l10n.vocabularyEchoReading,
                        background: t.youSoft,
                        foreground: t.youInk,
                        icon: Icon(EnjoyIcons.speak, size: 15, color: t.youInk),
                        onTap: actions.enabled ? actions.onShadowReading : null,
                      ),
                      _ContextActionPill(
                        key: const ValueKey('flashcard-open-player'),
                        tooltip: l10n.vocabularyOpenInPlayer,
                        label: l10n.vocabularyOpenInPlayer,
                        background: t.paper,
                        foreground: t.ink,
                        border: BorderSide(color: t.line),
                        icon: Icon(
                          EnjoyIcons.openExternal,
                          size: 14,
                          color: t.ink2,
                        ),
                        onTap: actions.enabled ? actions.onOpenInPlayer : null,
                      ),
                    ],
                  ),
                ] else if (!manual) ...[
                  SizedBox(height: t.space12),
                  Text(
                    l10n.vocabularyMediaUnavailable,
                    style: tt.bodySmall?.copyWith(color: t.ink3),
                  ),
                ],
                if (fetchState.mediaError != null) ...[
                  SizedBox(height: t.space8),
                  FlashcardSoftError(message: l10n.vocabularyMediaPlayFailed),
                ],
              ],
            ),
          ),
        ),
        if (contextState.hasMultiple) ...[
          SizedBox(height: t.space12),
          VocabularyContextPager(
            index: contextState.index,
            total: contextState.count,
            onPrevious: actions.enabled ? actions.onPreviousContext : null,
            onNext: actions.enabled ? actions.onNextContext : null,
          ),
        ],
        SizedBox(height: t.space20),
        _DetailLabel(l10n.vocabularyContextualTranslation),
        SizedBox(height: t.space8),
        if (translation != null)
          _StructuredContextualMarkdown(markdown: translation.translatedText)
        else if (!signedIn)
          const AuthRequiredCallout(
            surface: AuthRequiredSurface.lookupContextual,
            compact: true,
          )
        else if (fetchState.contextualFetchInFlight)
          Padding(
            padding: EdgeInsets.symmetric(vertical: t.space8),
            child: Row(
              children: [
                LoadingIcon(size: 16, strokeWidth: 2, color: t.brandInk),
                SizedBox(width: t.space12),
                Text(
                  l10n.vocabularyFetching,
                  style: tt.bodyMedium?.copyWith(color: t.ink2),
                ),
              ],
            ),
          )
        else ...[
          FlashcardAiErrorRetry(
            error: fetchState.contextualError,
            onRetry: actions.onFetchContextual,
            retryLabel: l10n.vocabularyFetchContextual,
          ),
        ],
      ],
    );
  }
}

class _ContextActionPill extends StatelessWidget {
  const _ContextActionPill({
    super.key,
    required this.tooltip,
    required this.label,
    required this.background,
    required this.foreground,
    required this.icon,
    required this.onTap,
    this.border = BorderSide.none,
  });

  final String tooltip;
  final String label;
  final Color background;
  final Color foreground;
  final Widget icon;
  final VoidCallback? onTap;
  final BorderSide border;

  @override
  Widget build(BuildContext context) {
    final minHeight = isMobilePlatform ? 44.0 : 34.0;
    return Tooltip(
      message: tooltip,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: background,
          shape: StadiumBorder(side: border),
        ),
        child: EnjoyPressable(
          shape: const StadiumBorder(),
          semanticsLabel: tooltip,
          excludeSemantics: true,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  icon,
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: foreground,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailLabel extends StatelessWidget {
  const _DetailLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return Text(
      text,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        color: t.ink3,
        fontWeight: FontWeight.w600,
        letterSpacing: enjoyLetterSpacing(context, 0.35),
        height: 1.2,
      ),
    );
  }
}

class _StructuredContextualMarkdown extends StatelessWidget {
  const _StructuredContextualMarkdown({required this.markdown});

  final String markdown;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final theme = Theme.of(context);
    final doc = parseContextualMarkdownDocument(markdown);
    final bodyStyle = buildLookupMarkdownStyleSheet(context, t).copyWith(
      p: theme.textTheme.bodyMedium?.copyWith(height: 1.55, color: t.ink2),
      blockSpacing: t.space8,
      h1: theme.textTheme.bodyMedium,
      h2: theme.textTheme.bodyMedium,
      h3: theme.textTheme.bodyMedium,
      h4: theme.textTheme.bodyMedium,
      h1Padding: EdgeInsets.zero,
      h2Padding: EdgeInsets.zero,
      h3Padding: EdgeInsets.zero,
      h4Padding: EdgeInsets.zero,
    );
    final translationStyle = bodyStyle.copyWith(
      p: theme.textTheme.bodyLarge?.copyWith(
        height: 1.5,
        color: t.ink,
        fontWeight: FontWeight.w500,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (doc.preamble.isNotEmpty)
          MarkdownBody(
            data: doc.preamble,
            selectable: true,
            styleSheet: translationStyle,
          ),
        for (final section in doc.sections) ...[
          SizedBox(height: doc.preamble.isNotEmpty ? t.space20 : t.space12),
          _DetailLabel(section.title),
          SizedBox(height: t.space8),
          MarkdownBody(
            data: section.body,
            selectable: true,
            styleSheet: bodyStyle,
          ),
        ],
      ],
    );
  }
}
