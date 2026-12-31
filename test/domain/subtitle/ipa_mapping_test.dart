import 'package:enjoy_player/domain/subtitle/ipa_mapping.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('onset consonant cluster stress placement', () {
    test('keeps initial s-clusters and three-consonant onsets intact', () {
      expect(formatPhonesAsFamiliarIpa(['s', 't', 'ˈɪ', 'l']), 'ˈstɪl');
      expect(formatPhonesAsFamiliarIpa(['s', 'p', 'ˈiː', 'k']), 'ˈspiːk');
      expect(formatPhonesAsFamiliarIpa(['s', 't', 'ɹ', 'ˈiː', 't']), 'ˈstriːt');
      expect(formatPhonesAsFamiliarIpa(['s', 'p', 'ɹ', 'ˈɪ', 'ŋ']), 'ˈsprɪŋ');
      expect(formatPhonesAsFamiliarIpa(['s', 'p', 'l', 'ˈæ', 'ʃ']), 'ˈsplæʃ');
      expect(formatPhonesAsFamiliarIpa(['s', 'k', 'ɹ', 'ˈiː', 'n']), 'ˈskriːn');
      expect(formatPhonesAsFamiliarIpa(['s', 'k', 'ˈaɪ']), 'ˈskaɪ');
      expect(formatPhonesAsFamiliarIpa(['s', 'm', 'ˈɔː', 'l']), 'ˈsmɔːl');
      expect(formatPhonesAsFamiliarIpa(['s', 'n', 'ˈoʊ']), 'ˈsnoʊ');
      expect(formatPhonesAsFamiliarIpa(['s', 'l', 'ˈiː', 'p']), 'ˈsliːp');
      expect(formatPhonesAsFamiliarIpa(['s', 'w', 'ˈɪ', 'm']), 'ˈswɪm');
      expect(formatPhonesAsFamiliarIpa(['p', 'l', 'ˈiː', 'z']), 'ˈpliːz');
      expect(formatPhonesAsFamiliarIpa(['t', 'ɹ', 'ˈaɪ']), 'ˈtraɪ');
    });

    test('keeps word-internal syllable onset clusters intact', () {
      expect(
        formatPhonesAsFamiliarIpa(['d', 'ɪ', 's', 't', 'ɹ', 'ˈɔɪ']),
        'dɪˈstrɔɪ',
      );
      expect(
        formatPhonesAsFamiliarIpa(['ɪ', 'k', 's', 'p', 'l', 'ˈeɪ', 'n']),
        'ɪkˈspleɪn',
      );
      expect(
        formatPhonesAsFamiliarIpa(['m', 'ɪ', 's', 't', 'ˈeɪ', 'k']),
        'mɪˈsteɪk',
      );
      expect(
        formatPhonesAsFamiliarIpa(['k', 'ə', 'm', 'p', 'l', 'ˈiː', 't']),
        'kəmˈpliːt',
      );
      expect(
        formatPhonesAsFamiliarIpa(['p', 'ɹ', 'ə', 'p', 'ˈoʊ', 'z', 'ə', 'l']),
        'prəˈpoʊzəl',
      );
      expect(
        formatPhonesAsFamiliarIpa(['d', 'iː', 't', 'ˈeɪ', 'l', 'z']),
        'diːˈteɪlz',
      );
      expect(
        formatPhonesAsFamiliarIpa(['æ', 't', 'l', 'ˈæ', 'n', 't', 'ɪ', 'k']),
        'ætˈlæntɪk',
      );
    });

    test('never jumps stress across an intervening vowel', () {
      expect(
        formatPhonesAsFamiliarIpa(['ɭi', 'ˌɪʈʃ', 'ɹ̩β', 'ɱn̩']),
        'liˌɪtʃrvmn',
      );
    });
  });

  group('IPA length mark normalization', () {
    test('kIpaMappings uses U+02D0 length mark instead of ASCII colon', () {
      for (final entry in kIpaMappings.entries) {
        expect(
          entry.value.contains(':'),
          isFalse,
          reason: '${entry.key} -> ${entry.value}',
        );
      }
      expect(convertIpaToNormal('ᵻ'), 'iː');
      expect(convertIpaToNormal('ɛː'), 'eː');
      expect(convertIpaToNormal('eː'), 'iː');
    });

    test(
      'formats proposal sentence words cleanly with U+02D0 length marks',
      () {
        expect(
          formatPhonesAsFamiliarIpa(['d', 'ᵻ', 't', 'ˈeɪ', 'l', 'z']),
          'diːˈteɪlz',
        );
        expect(formatPhonesAsFamiliarIpa(['s', 't', 'ˈɪ', 'l']), 'ˈstɪl');
        expect(formatPhonesAsFamiliarIpa(['n', 'ˈiː', 'd']), 'ˈniːd');
        expect(formatPhonesAsFamiliarIpa(['l', 'ˈaɪ', 'n']), 'ˈlaɪn');
        expect(formatPhonesAsFamiliarIpa(['ˌʌ', 'p']), 'ˌʌp');
      },
    );
  });
}
