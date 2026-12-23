import 'package:enjoy_player/features/craft/domain/craft_route.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('isContextualCraftUri distinguishes bottom-nav from player launch', () {
    expect(isContextualCraftUri(Uri.parse('/craft')), isFalse);
    expect(
      isContextualCraftUri(Uri.parse('/craft?from=player&mediaId=m1')),
      isTrue,
    );
    expect(
      isContextualCraftUri(Uri.parse('/player/m1/craft?pos=12.5&line=2')),
      isTrue,
    );
    expect(isContextualCraftUri(Uri.parse('/player/m1')), isFalse);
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
