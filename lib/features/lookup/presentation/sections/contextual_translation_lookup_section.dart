library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/lookup_markdown_style.dart';
import 'package:enjoy_player/features/ai/application/ai_result_cache.dart';
import 'package:enjoy_player/features/ai/application/ai_services.dart';
import 'package:enjoy_player/features/ai/domain/ai_kind.dart';
import 'package:enjoy_player/features/ai/domain/models/contextual_translation_result.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/auth_required_callout.dart';
import 'package:enjoy_player/features/lookup/application/lookup_credits_exhausted_provider.dart';
import 'package:enjoy_player/features/lookup/application/lookup_section_params.dart';
import 'package:enjoy_player/features/lookup/application/lookup_section_providers.dart'
    show lookupContextualTranslationCacheKey;
import 'package:enjoy_player/features/lookup/domain/lookup_request.dart';
import 'package:enjoy_player/features/lookup/presentation/lookup_credits_reporting.dart';
import 'package:enjoy_player/features/lookup/presentation/lookup_section_error_widget.dart';
import 'package:enjoy_player/features/lookup/presentation/widgets/lookup_ai_section_card.dart';
import 'package:enjoy_player/features/lookup/presentation/widgets/lookup_refresh_icon_button.dart';
import 'package:enjoy_player/features/lookup/presentation/widgets/lookup_section_shimmer.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

final Logger _log = logNamed('lookup.contextual');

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

    return LookupSectionShell(
      title: l10n.lookupSectionContextualTranslation,
      initiallyExpanded: false,
      leading: const Icon(EnjoyIcons.article),
      surface: AuthRequiredSurface.lookupContextual,
      bodyBuilder: (_) => _ContextualFetchBody(
        params: params,
        theme: theme,
        mdStyle: mdStyle,
        l10n: l10n,
      ),
    );
  }
}

/// Loads contextual translation outside an autoDispose [FutureProvider].
///
/// Riverpod can dispose/cancel an autoDispose future while the HTTP/LLM call is
/// still running; when the response arrives, state is never applied and the UI
/// stays on the loading shimmer. This widget keeps a single [Future] tied to
/// [ConsumerState] instead. Completed values are stored in
/// [AiResultCache<ContextualTranslationResult>].
class _ContextualFetchBody extends ConsumerStatefulWidget {
  const _ContextualFetchBody({
    required this.params,
    required this.theme,
    required this.mdStyle,
    required this.l10n,
  });

  final LookupContextualParams params;
  final ThemeData theme;
  final MarkdownStyleSheet mdStyle;
  final AppLocalizations l10n;

  @override
  ConsumerState<_ContextualFetchBody> createState() =>
      _ContextualFetchBodyState();
}

class _ContextualFetchBodyState extends ConsumerState<_ContextualFetchBody> {
  static const Duration _timeout = Duration(seconds: 120);

  Future<ContextualTranslationResult>? _future;

  /// Last successful result; kept visible while a refresh is in flight.
  ContextualTranslationResult? _staleSuccess;

  /// Last failure; drives the retry-in-flight row until the retry completes.
  Object? _lastError;

  bool _retryInFlight = false;
  bool _isL1Immediate = false;

  @override
  void initState() {
    super.initState();
    _beginFetch(forceRefresh: false, notify: false);
  }

  @override
  void dispose() {
    _silenceDetachedFuture(_future);
    super.dispose();
  }

  void _silenceDetachedFuture(Future<ContextualTranslationResult>? previous) {
    if (previous == null) return;
    unawaited(
      previous.then<void>(
        (_) {},
        onError: (Object e, StackTrace st) {
          assert(() {
            _log.finest('superseded contextual future finished', e, st);
            return true;
          }());
        },
      ),
    );
  }

  @override
  void didUpdateWidget(covariant _ContextualFetchBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.params != widget.params) {
      _staleSuccess = null;
      _lastError = null;
      _retryInFlight = false;
      _isL1Immediate = false;
      _beginFetch(forceRefresh: false, notify: true);
    }
  }

  void _beginFetch({required bool forceRefresh, bool notify = true}) {
    _silenceDetachedFuture(_future);

    final p = widget.params;
    final cache = ref.read(aiContextualTranslationCacheProvider);
    final key = lookupContextualTranslationCacheKey(p);
    final l1Hit = !forceRefresh
        ? cache.peek(kind: AiKind.contextualTranslation, key: key)
        : null;

    _log.info(
      'contextual translation request '
      'src=${p.sourceLanguage} tgt=${p.targetLanguage} '
      'textLen=${p.text.length} ctxLen=${p.context?.length ?? 0} '
      'forceRefresh=$forceRefresh',
    );

    ref
        .read(analyticsProvider)
        .capture(
          AnalyticsEvents.translationRequested,
          properties: AnalyticsEvents.translationRequestedProps(
            kind: AnalyticsEvents.kindContextual,
            cacheHit: l1Hit != null,
          ),
        );

    if (l1Hit != null) {
      _staleSuccess = l1Hit;
      _isL1Immediate = true;
      _retryInFlight = false;
      _lastError = null;
      _future = Future<ContextualTranslationResult>.value(l1Hit);
      if (notify && mounted) {
        setState(() {});
      }
      return;
    }

    _isL1Immediate = false;
    _future = () async {
      try {
        final r = await cache.lookup(
          kind: AiKind.contextualTranslation,
          key: key,
          sourceLanguage: p.sourceLanguage,
          targetLanguage: p.targetLanguage,
          loader: () async {
            final svc = ref.read(contextualTranslationServiceProvider);
            return svc
                .translate(
                  text: p.text,
                  sourceLanguage: p.sourceLanguage,
                  targetLanguage: p.targetLanguage,
                  context: p.context,
                )
                .timeout(
                  _timeout,
                  onTimeout: () {
                    throw TimeoutException(
                      'Contextual translation timed out after '
                      '${_timeout.inSeconds}s',
                    );
                  },
                );
          },
          forceRefresh: forceRefresh,
        );
        _log.info(
          'contextual translation ok outChars=${r.translatedText.length}',
        );
        return r;
      } catch (e, st) {
        _log.warning('contextual translation request failed', e, st);
        rethrow;
      }
    }();
    if (notify && mounted) {
      setState(() {});
    }
  }

  void _retryAfterError() {
    setState(() => _retryInFlight = true);
    _beginFetch(forceRefresh: true, notify: true);
  }

  Widget _resultStack({
    required bool isRefreshing,
    required VoidCallback onRefresh,
    required Widget body,
  }) {
    final t = EnjoyThemeTokens.of(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(
          padding: EdgeInsetsDirectional.only(end: t.space40),
          child: body,
        ),
        PositionedDirectional(
          top: 0,
          end: 0,
          child: LookupRefreshIconButton(
            l10n: widget.l10n,
            isRetrying: isRefreshing,
            onRetry: onRefresh,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final future = _future;
    if (future == null) {
      return const LookupSectionShimmer();
    }
    return FutureBuilder<ContextualTranslationResult>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          if (_staleSuccess != null) {
            final d = _staleSuccess!;
            if (_isL1Immediate) {
              scheduleLookupCreditsClear(
                context,
                ref,
                LookupSectionId.contextualTranslation,
                resultToken: d,
              );
            }
            return _resultStack(
              isRefreshing: !_isL1Immediate,
              onRefresh: () => _beginFetch(forceRefresh: true),
              body: d.translatedText.trim().isEmpty
                  ? Text(
                      widget.l10n.lookupEmpty,
                      style: widget.theme.textTheme.bodyMedium,
                    )
                  : MarkdownBody(
                      data: d.translatedText,
                      selectable: true,
                      styleSheet: widget.mdStyle,
                    ),
            );
          }
          if (_retryInFlight && _lastError != null) {
            return lookupSectionErrorWidget(
              context: context,
              ref: ref,
              l10n: widget.l10n,
              section: LookupSectionId.contextualTranslation,
              surface: AuthRequiredSurface.lookupContextual,
              error: _lastError!,
              onRetry: _retryAfterError,
              isRetrying: true,
            );
          }
          return const LookupSectionShimmer();
        }
        if (snapshot.hasError) {
          final e = snapshot.error!;
          _staleSuccess = null;
          _retryInFlight = false;
          _lastError = e;
          return lookupSectionErrorWidget(
            context: context,
            ref: ref,
            l10n: widget.l10n,
            section: LookupSectionId.contextualTranslation,
            surface: AuthRequiredSurface.lookupContextual,
            error: e,
            onRetry: _retryAfterError,
          );
        }
        final d = snapshot.data!;
        _staleSuccess = d;
        _isL1Immediate = false;
        _retryInFlight = false;
        _lastError = null;
        scheduleLookupCreditsClear(
          context,
          ref,
          LookupSectionId.contextualTranslation,
          resultToken: d,
        );
        return _resultStack(
          isRefreshing: false,
          onRefresh: () => _beginFetch(forceRefresh: true, notify: true),
          body: d.translatedText.trim().isEmpty
              ? Text(
                  widget.l10n.lookupEmpty,
                  style: widget.theme.textTheme.bodyMedium,
                )
              : MarkdownBody(
                  data: d.translatedText,
                  selectable: true,
                  styleSheet: widget.mdStyle,
                ),
        );
      },
    );
  }
}
