/// Markdown styling for lookup sheet AI sections.
library;

import 'package:enjoy_player/core/cache/lru_store.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:material_ui/material_ui.dart';

final L1Store<_LookupMarkdownCacheKey, MarkdownStyleSheet>
_lookupMarkdownStyleCache =
    L1Store<_LookupMarkdownCacheKey, MarkdownStyleSheet>(capacity: 8);

int _debugLookupMarkdownBuildCount = 0;

@visibleForTesting
int get debugLookupMarkdownBuildCount => _debugLookupMarkdownBuildCount;

@visibleForTesting
void debugResetLookupMarkdownStyleCache() {
  _lookupMarkdownStyleCache.clear();
  _debugLookupMarkdownBuildCount = 0;
}

final class _LookupMarkdownCacheKey {
  const _LookupMarkdownCacheKey({
    required this.scheme,
    required this.textTheme,
    required this.monoStyle,
    required this.sunk,
    required this.line,
    required this.space4,
    required this.space8,
    required this.space12,
    required this.space16,
    required this.radiusSm,
  });

  final ColorScheme scheme;
  final TextTheme textTheme;
  final TextStyle? monoStyle;
  final Color sunk;
  final Color line;
  final double space4;
  final double space8;
  final double space12;
  final double space16;
  final double radiusSm;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _LookupMarkdownCacheKey &&
          scheme == other.scheme &&
          textTheme == other.textTheme &&
          monoStyle == other.monoStyle &&
          sunk == other.sunk &&
          line == other.line &&
          space4 == other.space4 &&
          space8 == other.space8 &&
          space12 == other.space12 &&
          space16 == other.space16 &&
          radiusSm == other.radiusSm;

  @override
  int get hashCode => Object.hash(
    scheme,
    textTheme,
    monoStyle,
    sunk,
    line,
    space4,
    space8,
    space12,
    space16,
    radiusSm,
  );
}

/// Markdown styles aligned with Enjoy's Duet theme.
///
/// Avoids [MarkdownStyleSheet.fromTheme], which hard-codes light-blue
/// blockquotes and other light-mode defaults that clash with our surfaces.
MarkdownStyleSheet buildLookupMarkdownStyleSheet(
  BuildContext context,
  EnjoyThemeTokens tokens,
) {
  final theme = Theme.of(context);
  final scheme = theme.colorScheme;
  final textTheme = theme.textTheme;
  final monoBase = theme.extension<TranscriptTypographyTokens>()?.monoStyle;
  final key = _LookupMarkdownCacheKey(
    scheme: scheme,
    textTheme: textTheme,
    monoStyle: monoBase,
    sunk: tokens.sunk,
    line: tokens.line,
    space4: tokens.space4,
    space8: tokens.space8,
    space12: tokens.space12,
    space16: tokens.space16,
    radiusSm: tokens.radiusSm,
  );
  final cached = _lookupMarkdownStyleCache.peek(key);
  if (cached != null) return cached;

  _debugLookupMarkdownBuildCount++;
  final sheet = _buildLookupMarkdownStyleSheetUncached(
    context,
    theme,
    scheme,
    tokens,
  );
  _lookupMarkdownStyleCache.put(key, sheet);
  return sheet;
}

MarkdownStyleSheet _buildLookupMarkdownStyleSheetUncached(
  BuildContext context,
  ThemeData theme,
  ColorScheme scheme,
  EnjoyThemeTokens tokens,
) {
  final body = theme.textTheme.bodyMedium;
  final calloutFill = tokens.sunk;
  final subtleBorder = tokens.line;
  final monospaceSize = (body?.fontSize ?? 14) * 0.92;

  return MarkdownStyleSheet(
    a: body?.copyWith(
      color: scheme.primary,
      decoration: TextDecoration.underline,
      decorationColor: scheme.primary.withValues(alpha: 0.5),
    ),
    p: body?.copyWith(height: 1.45),
    blockSpacing: tokens.space8,
    h1: theme.textTheme.headlineSmall,
    h1Padding: EdgeInsets.only(top: tokens.space12, bottom: tokens.space4),
    h2: theme.textTheme.titleLarge?.copyWith(
      fontWeight: FontWeight.w600,
      height: 1.2,
    ),
    h2Padding: EdgeInsets.only(top: tokens.space8, bottom: tokens.space4),
    h3: theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w600,
      height: 1.2,
    ),
    h3Padding: EdgeInsets.only(top: tokens.space8, bottom: tokens.space4),
    h4: theme.textTheme.titleSmall?.copyWith(
      fontWeight: FontWeight.w600,
      height: 1.25,
    ),
    em: const TextStyle(fontStyle: FontStyle.italic),
    strong: body?.copyWith(fontWeight: FontWeight.w600),
    del: const TextStyle(decoration: TextDecoration.lineThrough),
    code: enjoyMonoStyle(
      context,
      size: monospaceSize,
      weight: FontWeight.w500,
    ).copyWith(backgroundColor: calloutFill, color: scheme.onSurface),
    blockquote: body?.copyWith(color: scheme.onSurfaceVariant, height: 1.45),
    blockquotePadding: EdgeInsets.fromLTRB(
      tokens.space12,
      tokens.space8,
      tokens.space12,
      tokens.space8,
    ),
    blockquoteDecoration: BoxDecoration(
      color: calloutFill,
      borderRadius: BorderRadius.circular(tokens.radiusSm),
      border: Border.all(color: subtleBorder),
    ),
    codeblockPadding: EdgeInsets.all(tokens.space12),
    codeblockDecoration: BoxDecoration(
      color: calloutFill,
      borderRadius: BorderRadius.circular(tokens.radiusSm),
      border: Border.all(color: subtleBorder),
    ),
    horizontalRuleDecoration: BoxDecoration(
      border: Border(top: BorderSide(color: subtleBorder)),
    ),
    listIndent: tokens.space16,
    listBullet: body?.copyWith(color: scheme.onSurfaceVariant),
    tableHead: body?.copyWith(fontWeight: FontWeight.w600),
    tableBody: body,
    tableBorder: TableBorder.all(color: subtleBorder),
    tableCellsPadding: EdgeInsets.symmetric(
      horizontal: tokens.space12,
      vertical: tokens.space8,
    ),
  );
}
