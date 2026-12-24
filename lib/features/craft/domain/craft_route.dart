/// Route helpers distinguishing bottom-nav Craft from player-launched Craft.
library;

const String kCraftBottomNavRoutePath = '/craft';

final class CraftReturnContext {
  const CraftReturnContext({
    required this.mediaId,
    this.positionSec,
    this.endSec,
    this.lineIndex,
    this.quoteText,
  });

  final String mediaId;
  final double? positionSec;
  final double? endSec;
  final int? lineIndex;
  final String? quoteText;

  String get normalizedQuote => (quoteText ?? '').trim();
}

String? redirectLegacyCraft(Uri uri) {
  if (uri.path != kCraftBottomNavRoutePath) return null;
  final context = parseCraftReturnContext(uri);
  return context == null ? null : craftContextualRoutePath(context);
}

String craftContextualRoutePath(CraftReturnContext context) {
  final params = <String, String>{};
  if (context.positionSec != null) {
    params['pos'] = _formatSec(context.positionSec!);
  }
  if (context.endSec != null) {
    params['end'] = _formatSec(context.endSec!);
  }
  if (context.lineIndex != null) {
    params['line'] = context.lineIndex!.toString();
  }
  final quote = context.normalizedQuote;
  if (quote.isNotEmpty) {
    params['quote'] = quote;
  }
  return Uri(
    pathSegments: ['', 'player', context.mediaId, 'craft'],
    queryParameters: params.isEmpty ? null : params,
  ).toString();
}

CraftReturnContext? parseCraftReturnContext(Uri uri) {
  final segments = uri.pathSegments;
  String? mediaId;
  if (segments.length == 3 &&
      segments[0] == 'player' &&
      segments[1].isNotEmpty &&
      segments[2] == 'craft') {
    mediaId = segments[1];
  } else if (uri.path == kCraftBottomNavRoutePath &&
      uri.queryParameters['from'] == 'player') {
    final paramId = uri.queryParameters['mediaId']?.trim();
    if (paramId != null && paramId.isNotEmpty) {
      mediaId = paramId;
    }
  }
  if (mediaId == null ||
      mediaId.trim().isEmpty ||
      mediaId == '.' ||
      mediaId == '..' ||
      mediaId.contains('/')) {
    return null;
  }
  final q = uri.queryParameters;
  final quote = q['quote']?.trim();
  return CraftReturnContext(
    mediaId: mediaId,
    positionSec: _parseSec(q['pos']),
    endSec: _parseSec(q['end']),
    lineIndex: int.tryParse(q['line'] ?? ''),
    quoteText: (quote == null || quote.isEmpty) ? null : quote,
  );
}

double? _parseSec(String? raw) {
  final value = double.tryParse(raw ?? '');
  return value != null && value.isFinite ? value : null;
}

String _formatSec(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toString();
