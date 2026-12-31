import 'package:enjoy_player/core/utils/html_clean.dart';
import 'package:enjoy_player/core/utils/html_entities.dart';
import 'package:enjoy_player/domain/subtitle/subtitle_markup_parser.dart';
import 'package:flutter_test/flutter_test.dart';

String _markupText(String input) =>
    parseSubtitleMarkup(input).map((segment) => segment.text).join();

void main() {
  group('decodeHtmlEntity', () {
    test('decodes the named entity set', () {
      expect(decodeHtmlEntity('&amp;'), '&');
      expect(decodeHtmlEntity('&lt;'), '<');
      expect(decodeHtmlEntity('&gt;'), '>');
      expect(decodeHtmlEntity('&quot;'), '"');
      expect(decodeHtmlEntity('&apos;'), "'");
    });

    test('decodes decimal and hex numeric references', () {
      expect(decodeHtmlEntity('&#39;'), "'");
      expect(decodeHtmlEntity('&#65;'), 'A');
      expect(decodeHtmlEntity('&#x27;'), "'");
      expect(decodeHtmlEntity('&#x41;'), 'A');
      expect(decodeHtmlEntity('&#X41;'), 'A');
    });

    test('returns unknown named entities unchanged', () {
      expect(decodeHtmlEntity('&nbsp;'), '&nbsp;');
      expect(decodeHtmlEntity('&AMP;'), '&AMP;');
    });

    test('returns unparsable numeric references unchanged', () {
      expect(decodeHtmlEntity('&#xZZ;'), '&#xZZ;');
      expect(decodeHtmlEntity('&#abc;'), '&#abc;');
      expect(decodeHtmlEntity('&#;'), '&#;');
      expect(decodeHtmlEntity('&#x;'), '&#x;');
    });

    test('returns input that is not an entity unchanged', () {
      expect(decodeHtmlEntity('&'), '&');
      expect(decodeHtmlEntity('&;'), '&;');
      expect(decodeHtmlEntity('amp'), 'amp');
      expect(decodeHtmlEntity(''), '');
      expect(decodeHtmlEntity('&#39'), '&#39');
    });
  });

  group('htmlDecode / parseSubtitleMarkup parity', () {
    const corpus = <String>[
      '&amp;',
      '&lt;',
      '&gt;',
      '&quot;',
      '&apos;',
      '&#39;',
      '&#65;',
      '&#x27;',
      '&#x41;',
      '&#X41;',
      '&#X27;',
      '&nbsp;',
      '&#xZZ;',
      '&#abc;',
      '&#;',
      '&#x;',
      'A&amp;B',
      '&#39;test&#39;',
      '&lt;b&gt;',
      '&#60;bold&#62;',
      'plain text',
      'A & B',
      'end&',
    ];

    test('both entry points decode the same corpus', () {
      for (final input in corpus) {
        expect(htmlDecode(input), _markupText(input), reason: input);
      }
    });

    test('uppercase hex references decode through both entry points', () {
      expect(htmlDecode('&#X41;'), 'A');
      expect(_markupText('&#X41;'), 'A');
    });

    test('each entry point keeps its own entity framing', () {
      expect(htmlDecode('& x &amp;;'), '& x &;');
      expect(_markupText('& x &amp;;'), '& x &amp;;');
    });
  });
}
