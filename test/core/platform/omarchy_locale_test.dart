import 'dart:io';
import 'dart:ui' show Locale;

import 'package:enjoy_player/core/platform/omarchy_locale.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../helpers/temp_dir_cleanup.dart';

void main() {
  group('parseOmarchyLanguageCode', () {
    test('parses simple, regional, and script language tags', () {
      expect(parseOmarchyLanguageCode('en\n'), const Locale('en'));
      expect(parseOmarchyLanguageCode('ja'), const Locale('ja'));
      expect(parseOmarchyLanguageCode('ko'), const Locale('ko'));
      expect(parseOmarchyLanguageCode('ar'), const Locale('ar'));
      expect(parseOmarchyLanguageCode('zh-CN'), const Locale('zh', 'CN'));
      expect(parseOmarchyLanguageCode('zh_cn\n'), const Locale('zh', 'CN'));
      expect(parseOmarchyLanguageCode('pt-BR'), const Locale('pt', 'BR'));
    });

    test('returns null for empty or invalid values', () {
      expect(parseOmarchyLanguageCode(''), isNull);
      expect(parseOmarchyLanguageCode('   \n  '), isNull);
      expect(parseOmarchyLanguageCode('invalid_code_123'), isNull);
    });
  });

  group('readOmarchyLanguage', () {
    late Directory configHome;

    setUp(() {
      configHome = Directory.systemTemp.createTempSync('omarchy_locale_test');
    });

    tearDown(() {
      deleteTempDir(configHome);
    });

    test('reads language file from config directory on Linux', () {
      final omarchyDir = Directory(p.join(configHome.path, 'omarchy'))
        ..createSync(recursive: true);
      File(p.join(omarchyDir.path, 'language')).writeAsStringSync('zh-CN\n');

      expect(
        readOmarchyLanguage(
          configHomeOverride: configHome.path,
          isLinuxOverride: true,
        ),
        const Locale('zh', 'CN'),
      );
      expect(
        readOmarchyLanguage(
          configHomeOverride: configHome.path,
          isLinuxOverride: false,
        ),
        isNull,
      );
    });

    test('returns null when file is missing', () {
      expect(
        readOmarchyLanguage(
          configHomeOverride: configHome.path,
          isLinuxOverride: true,
        ),
        isNull,
      );
    });

    test(
      'readOmarchyLanguageAsync reads file and handles missing path',
      () async {
        expect(
          await readOmarchyLanguageAsync(
            configHomeOverride: configHome.path,
            isLinuxOverride: true,
          ),
          isNull,
        );
        final omarchyDir = Directory(p.join(configHome.path, 'omarchy'))
          ..createSync(recursive: true);
        await File(p.join(omarchyDir.path, 'language')).writeAsString('ja\n');

        expect(
          await readOmarchyLanguageAsync(
            configHomeOverride: configHome.path,
            isLinuxOverride: true,
          ),
          const Locale('ja'),
        );
        expect(
          await readOmarchyLanguageAsync(
            configHomeOverride: configHome.path,
            isLinuxOverride: false,
          ),
          isNull,
        );
      },
    );
  });

  group('resolveLinuxDeviceLocales', () {
    test('prepends Omarchy locale and deduplicates existing entries', () {
      final resolved = resolveLinuxDeviceLocales(
        platformLocales: const [Locale('en', 'US'), Locale('ja'), Locale('ko')],
        omarchyLocale: const Locale('ja'),
      );
      expect(resolved, const [Locale('ja'), Locale('en', 'US'), Locale('ko')]);
    });

    test('returns platformLocales unchanged when omarchyLocale is null', () {
      const platform = [Locale('en', 'US')];
      expect(
        resolveLinuxDeviceLocales(platformLocales: platform),
        same(platform),
      );
    });
  });
}
