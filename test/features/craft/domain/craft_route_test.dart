import 'package:enjoy_player/features/craft/domain/craft_route.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('invalid timing cannot break a redirect or reach the player', () {
    for (final value in ['Infinity', '-Infinity', 'NaN', '1e309']) {
      final legacy = Uri.parse(
        '/craft?from=player&mediaId=m1&pos=$value&end=$value',
      );
      expect(redirectLegacyCraft(legacy), '/player/m1/craft');
    }
    expect(parseCraftReturnContext(Uri.parse('/player/%20/craft')), isNull);
  });
  test('only a complete legacy player link redirects, exactly once', () {
    for (final query in [
      '',
      '?from=player',
      '?from=player&mediaId=%20',
      '?from=player&mediaId=..',
      '?mediaId=m1',
    ]) {
      final uri = Uri.parse('/craft$query');
      expect(redirectLegacyCraft(uri), isNull);
      expect(parseCraftReturnContext(uri), isNull);
    }
    final target = Uri.parse(
      redirectLegacyCraft(
        Uri.parse(
          '/craft?from=player&mediaId=m1&pos=12.5&end=15&line=2&quote=a%26b',
        ),
      )!,
    );
    expect(target.path, '/player/m1/craft');
    expect(target.queryParameters, {
      'pos': '12.5',
      'end': '15',
      'line': '2',
      'quote': 'a&b',
    });
    expect(redirectLegacyCraft(target), isNull);
  });

  test('craftContextualRoutePath round-trips position, line, and quote', () {
    const original = CraftReturnContext(
      mediaId: 'media-42',
      positionSec: 12.5,
      endSec: 16.0,
      lineIndex: 3,
      quoteText: 'I was wondering if you could give me a hand.',
    );

    final path = craftContextualRoutePath(original);
    final parsed = parseCraftReturnContext(Uri.parse(path));

    expect(path, startsWith('/player/media-42/craft?'));
    expect(parsed, isNotNull);
    expect(parsed!.mediaId, 'media-42');
    expect(parsed.positionSec, 12.5);
    expect(parsed.endSec, 16);
    expect(parsed.lineIndex, 3);
    expect(parsed.quoteText, 'I was wondering if you could give me a hand.');
  });

  test('parseCraftReturnContext supports legacy query form', () {
    final parsed = parseCraftReturnContext(
      Uri.parse('/craft?from=player&mediaId=m9&pos=4&line=1'),
    );

    expect(parsed, isNotNull);
    expect(parsed!.mediaId, 'm9');
    expect(parsed.positionSec, 4);
    expect(parsed.lineIndex, 1);
  });
}
