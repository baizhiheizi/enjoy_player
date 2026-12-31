import 'package:flutter_test/flutter_test.dart';
import 'package:forced_alignment/forced_alignment.dart';
import 'package:forced_alignment/src/synth/espeak_events.dart';
import 'package:forced_alignment/src/synth/espeak_reference_words.dart';
import 'package:forced_alignment/src/synth/espeak_token_mapping.dart';

import 'helpers/espeak_word_event_fixtures.dart';

/// Regression coverage for issue #621: IPA enrichment must not change the
/// source orthography. Word events are captured verbatim from eSpeak-NG
/// (en-US) for the reported cues plus edge-case sentences.
void main() {
  group('buildReferenceWords keeps the tokenizer orthography', () {
    for (final cue in capturedCues) {
      test(cue.text, () {
        final words = buildReferenceWords(
          text: cue.text,
          duration: cue.durationSeconds,
          wordEvents: cueWordEvents(cue),
          phoneEvents: const [],
        );
        expect(words.map((w) => w.text), tokenizeWords(cue.text));
      });
    }
  });

  test('cue 1 restores both articles and Manhattan', () {
    final words = _build(cueArticles);
    expect(words.where((w) => w.text == 'the'), hasLength(2));
    final mid = words.firstWhere((w) => w.text == 'mid');
    final manhattan = words.firstWhere((w) => w.text == 'Manhattan');
    final is_ = words.firstWhere((w) => w.text == 'is');
    expect(manhattan.startTime, closeTo(mid.endTime, 1e-9));
    expect(manhattan.endTime, closeTo(is_.startTime, 1e-9));
    expect(manhattan.endTime, greaterThan(manhattan.startTime));
  });

  test('cue 2 keeps 77 as one display item with merged phones', () {
    final phones = <EspeakPhoneEvent>[
      for (var ms = 2380; ms < 3200; ms += 100)
        EspeakPhoneEvent(phone: 's', audioMs: ms, textPosition: 46),
    ];
    final words = buildReferenceWords(
      text: cueNumeral.text,
      duration: cueNumeral.durationSeconds,
      wordEvents: cueWordEvents(cueNumeral),
      phoneEvents: phones,
    );
    expect(words.where((w) => w.text == '77'), hasLength(1));
    final index = words.indexWhere((w) => w.text == '77');
    final seventySeven = words[index];
    final years = words.firstWhere((w) => w.text == 'years');
    expect(seventySeven.startTime, closeTo(2.368, 1e-9));
    expect(seventySeven.endTime, closeTo(years.startTime, 1e-9));
    expect(seventySeven.phones, hasLength(phones.length));
    for (final phone in seventySeven.phones) {
      expect(phone.wordIndex, index);
      expect(phone.startTime, greaterThanOrEqualTo(seventySeven.startTime));
      expect(phone.endTime, lessThanOrEqualTo(seventySeven.endTime));
    }
  });

  test('cue 3 relabels zero-length events to their own tokens', () {
    final words = _build(cueHyphens);
    final table = words.firstWhere((w) => w.text == 'table');
    final legs = words.firstWhere((w) => w.text == 'legs');
    final three = words.firstWhere((w) => w.text == 'three');
    final four = words.firstWhere((w) => w.text == 'four');
    final inAfterLegs = words[words.indexOf(legs) + 1];
    expect(table.startTime, closeTo(3.293, 1e-9));
    expect(table.endTime, closeTo(three.startTime, 1e-9));
    expect(legs.startTime, greaterThan(four.startTime));
    expect(inAfterLegs.text, 'in');
    expect(legs.endTime, closeTo(inAfterLegs.startTime, 1e-9));
  });

  test('cue 3 splits white-haired across the single white event', () {
    final words = _build(cueHyphens);
    final white = words.firstWhere((w) => w.text == 'white');
    final haired = words.firstWhere((w) => w.text == 'haired');
    final man = words.firstWhere((w) => w.text == 'man');
    expect(haired.startTime, closeTo(white.endTime, 1e-9));
    expect(haired.endTime, closeTo(man.startTime, 1e-9));
    expect(haired.endTime, greaterThan(haired.startTime));
  });

  test('token spans tile from the first event to the duration', () {
    for (final cue in capturedCues) {
      final words = _build(cue);
      for (var i = 0; i < words.length; i++) {
        expect(words[i].startTime, lessThanOrEqualTo(words[i].endTime));
        if (i + 1 < words.length) {
          expect(words[i].endTime, closeTo(words[i + 1].startTime, 1e-9));
        } else {
          expect(words[i].endTime, closeTo(cue.durationSeconds, 1e-9));
        }
      }
    }
  });

  test('leading punctuation keeps its silence before the first word', () {
    final words = _build(cueQuoted);
    expect(words.first.text, 'Well');
    expect(words.first.startTime, closeTo(0.109, 1e-9));
    expect(words.first.endTime, closeTo(words[1].startTime, 1e-9));
  });

  test('every token of the emoji sentence is claimed in order', () {
    final words = _build(cueEmoji);
    final scored = words.last;
    expect(scored.text, 'scored');
    expect(scored.startTime, greaterThan(0));
    expect(scored.endTime, closeTo(cueEmoji.durationSeconds, 1e-9));
    final loudly = words.firstWhere((w) => w.text == 'loudly');
    final when = words.firstWhere((w) => w.text == 'when');
    expect(loudly.endTime, closeTo(when.startTime, 1e-9));
  });

  test('out-of-order event times stay monotone and throw-free', () {
    final words = buildReferenceWords(
      text: 'hello world foo',
      duration: 1.0,
      wordEvents: const [
        EspeakWordEvent(textPosition: 10, length: 5, audioMs: 900),
        EspeakWordEvent(textPosition: 1, length: 5, audioMs: 100),
        EspeakWordEvent(textPosition: 7, length: 4, audioMs: 500),
      ],
      phoneEvents: const [
        EspeakPhoneEvent(phone: 'ə', audioMs: 500, textPosition: 1),
        EspeakPhoneEvent(phone: 'w', audioMs: 500, textPosition: 0),
      ],
      requireWordEvents: true,
    );
    expect(words.map((w) => w.text), ['hello', 'world', 'foo']);
    for (var i = 0; i < words.length; i++) {
      expect(words[i].startTime, lessThanOrEqualTo(words[i].endTime));
      if (i + 1 < words.length) {
        expect(words[i].startTime, lessThanOrEqualTo(words[i + 1].startTime));
      }
      for (final phone in words[i].phones) {
        expect(phone.startTime, greaterThanOrEqualTo(words[i].startTime));
        expect(phone.endTime, lessThanOrEqualTo(words[i].endTime));
      }
    }
    expect(words[0].phones.map((p) => p.phone), ['ə']);
    expect(words[1].phones.map((p) => p.phone), ['w']);
  });

  test('preserves tied-timestamp l/z order over >32 phones and prevents cross-word bleed', () {
    const sentence = 'We still need to line up a few details on this proposal.';
    final wordEvents = <EspeakWordEvent>[
      const EspeakWordEvent(textPosition: 1, length: 2, audioMs: 0),
      const EspeakWordEvent(textPosition: 4, length: 5, audioMs: 120),
      const EspeakWordEvent(textPosition: 10, length: 4, audioMs: 380),
      const EspeakWordEvent(textPosition: 15, length: 2, audioMs: 600),
      const EspeakWordEvent(textPosition: 18, length: 4, audioMs: 700),
      const EspeakWordEvent(textPosition: 23, length: 2, audioMs: 950),
      const EspeakWordEvent(textPosition: 26, length: 1, audioMs: 1120),
      const EspeakWordEvent(textPosition: 28, length: 3, audioMs: 1180),
      const EspeakWordEvent(textPosition: 32, length: 7, audioMs: 1380),
      const EspeakWordEvent(textPosition: 40, length: 2, audioMs: 1850),
      const EspeakWordEvent(textPosition: 43, length: 4, audioMs: 1980),
      const EspeakWordEvent(textPosition: 48, length: 8, audioMs: 2150),
    ];
    final phoneEvents = <EspeakPhoneEvent>[
      const EspeakPhoneEvent(phone: 'w', audioMs: 0, textPosition: 1),
      const EspeakPhoneEvent(phone: 'iː', audioMs: 60, textPosition: 1),
      const EspeakPhoneEvent(phone: 's', audioMs: 120, textPosition: 4),
      const EspeakPhoneEvent(phone: 't', audioMs: 180, textPosition: 4),
      const EspeakPhoneEvent(phone: 'ˈɪ', audioMs: 250, textPosition: 4),
      const EspeakPhoneEvent(phone: 'l', audioMs: 380, textPosition: 4),
      const EspeakPhoneEvent(phone: 'n', audioMs: 380, textPosition: 10),
      const EspeakPhoneEvent(phone: 'ˈiː', audioMs: 440, textPosition: 10),
      const EspeakPhoneEvent(phone: 'd', audioMs: 540, textPosition: 10),
      const EspeakPhoneEvent(phone: 't', audioMs: 600, textPosition: 15),
      const EspeakPhoneEvent(phone: 'ə', audioMs: 650, textPosition: 15),
      const EspeakPhoneEvent(phone: 'l', audioMs: 700, textPosition: 18),
      const EspeakPhoneEvent(phone: 'ˈaɪ', audioMs: 780, textPosition: 18),
      const EspeakPhoneEvent(phone: 'n', audioMs: 950, textPosition: 18),
      const EspeakPhoneEvent(phone: 'ˌʌ', audioMs: 950, textPosition: 23),
      const EspeakPhoneEvent(phone: 'p', audioMs: 1050, textPosition: 23),
      const EspeakPhoneEvent(phone: 'ə', audioMs: 1120, textPosition: 26),
      const EspeakPhoneEvent(phone: 'f', audioMs: 1180, textPosition: 28),
      const EspeakPhoneEvent(phone: 'j', audioMs: 1240, textPosition: 28),
      const EspeakPhoneEvent(phone: 'ˈuː', audioMs: 1300, textPosition: 28),
      const EspeakPhoneEvent(phone: 'd', audioMs: 1380, textPosition: 32),
      const EspeakPhoneEvent(phone: 'iː', audioMs: 1450, textPosition: 32),
      const EspeakPhoneEvent(phone: 't', audioMs: 1540, textPosition: 32),
      const EspeakPhoneEvent(phone: 'ˈeɪ', audioMs: 1620, textPosition: 32),
      const EspeakPhoneEvent(phone: 'l', audioMs: 1750, textPosition: 32),
      const EspeakPhoneEvent(phone: 'z', audioMs: 1750, textPosition: 32),
      const EspeakPhoneEvent(phone: 'ɑː', audioMs: 1850, textPosition: 40),
      const EspeakPhoneEvent(phone: 'n', audioMs: 1920, textPosition: 40),
      const EspeakPhoneEvent(phone: 'ð', audioMs: 1980, textPosition: 43),
      const EspeakPhoneEvent(phone: 'ɪ', audioMs: 2040, textPosition: 43),
      const EspeakPhoneEvent(phone: 's', audioMs: 2100, textPosition: 43),
      const EspeakPhoneEvent(phone: 'p', audioMs: 2150, textPosition: 48),
      const EspeakPhoneEvent(phone: 'ɹ', audioMs: 2210, textPosition: 48),
      const EspeakPhoneEvent(phone: 'ə', audioMs: 2270, textPosition: 48),
      const EspeakPhoneEvent(phone: 'p', audioMs: 2340, textPosition: 48),
      const EspeakPhoneEvent(phone: 'ˈoʊ', audioMs: 2420, textPosition: 48),
      const EspeakPhoneEvent(phone: 'z', audioMs: 2540, textPosition: 48),
      const EspeakPhoneEvent(phone: 'ə', audioMs: 2620, textPosition: 48),
      const EspeakPhoneEvent(phone: 'l', audioMs: 2700, textPosition: 48),
    ];
    expect(phoneEvents.length, greaterThan(32));

    final words = buildReferenceWords(
      text: sentence,
      duration: 2.8,
      wordEvents: wordEvents,
      phoneEvents: phoneEvents,
    );
    final byWord = {
      for (final w in words) w.text: w.phones.map((p) => p.phone).toList(),
    };
    expect(byWord['still'], ['s', 't', 'ˈɪ', 'l']);
    expect(byWord['need'], ['n', 'ˈiː', 'd']);
    expect(byWord['line'], ['l', 'ˈaɪ', 'n']);
    expect(byWord['up'], ['ˌʌ', 'p']);
    expect(byWord['details'], ['d', 'iː', 't', 'ˈeɪ', 'l', 'z']);
    expect(byWord['proposal'], ['p', 'ɹ', 'ə', 'p', 'ˈoʊ', 'z', 'ə', 'l']);
    for (final word in words) {
      for (final phone in word.phones) {
        expect(phone.startTime, greaterThanOrEqualTo(word.startTime));
        expect(phone.endTime, lessThanOrEqualTo(word.endTime));
        expect(phone.startTime, lessThanOrEqualTo(phone.endTime));
      }
    }
  });

  test('no word events falls back to token spans', () {
    final words = buildReferenceWords(
      text: 'hello world',
      duration: 1.0,
      wordEvents: const [],
      phoneEvents: const [],
      requireWordEvents: false,
    );
    expect(words.map((w) => w.text), ['hello', 'world']);
    expect(
      () => buildReferenceWords(
        text: 'hello world',
        duration: 1.0,
        wordEvents: const [],
        phoneEvents: const [],
      ),
      throwsA(isA<SpokenReferenceException>()),
    );
  });

  test('fallback path threads the injected phone events', () {
    final words = buildReferenceWords(
      text: 'hello world',
      duration: 1.0,
      wordEvents: const [],
      phoneEvents: const [
        EspeakPhoneEvent(phone: 'h', audioMs: 10, textPosition: 1),
        EspeakPhoneEvent(phone: 'w', audioMs: 20, textPosition: 7),
      ],
      requireWordEvents: false,
    );
    expect(words[0].phones.single.phone, 'h');
    expect(words[1].phones.single.phone, 'w');
  });

  group('mapWordEventsToTokenSpans', () {
    test('resolves the documented collisions', () {
      final spans = tokenizeWordSpans(cueNumeral.text);
      final owners = mapWordEventsToTokenSpans(spans, const [
        0,
        3,
        7,
        13,
        16,
        21,
        30,
        35,
        41,
        45,
        46,
        48,
        54,
        59,
        62,
        66,
        71,
        74,
        80,
        90,
      ]);
      final token77 = spans.indexWhere((s) => s.text == '77');
      expect(owners[9], token77);
      expect(owners[10], token77);
      expect(owners, everyElement(lessThan(spans.length)));

      final spans3 = tokenizeWordSpans(cueHyphens.text);
      final owners3 = mapWordEventsToTokenSpans(spans3, const [72, 106]);
      expect(spans3[owners3[0]].text, 'table');
      expect(spans3[owners3[1]].text, 'legs');
    });

    test('keeps one token across combining marks and curly apostrophes', () {
      expect(tokenizeWords('resume\u0301'), ['resume\u0301']);
      expect(tokenizeWords("don't don’t ‘tis"), ["don't", 'don’t', '‘tis']);
    });

    test(
      'codePointOffsetTable handles BMP, surrogate pairs, and lone surrogates',
      () {
        expect(codePointOffsetTable('hello world'), isNull);
        expect(codePointOffsetTable('😀'), [0, 2]);
        expect(codePointOffsetTable('a😀b🎉c'), [0, 1, 3, 4, 6, 7]);
        expect(codePointOffsetTable('a\uD800b'), isNull);
        expect(codePointOffsetTable('\uD800😀'), [0, 1, 3]);
      },
    );
  });
}

List<ReferenceWord> _build(CapturedCue cue) {
  return buildReferenceWords(
    text: cue.text,
    duration: cue.durationSeconds,
    wordEvents: cueWordEvents(cue),
    phoneEvents: const [],
  );
}
