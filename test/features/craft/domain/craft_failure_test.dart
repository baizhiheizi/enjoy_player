import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/craft/presentation/craft_failure_l10n.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CraftFailure sealed hierarchy', () {
    test('CraftTranslateFailure uses retry and craftFailureTranslate', () {
      const f = CraftTranslateFailure();
      expect(f.action, CraftFailureAction.retry);
      expect(f.detail, isNull);
    });

    test('CraftTranslateFailure carries an optional detail', () {
      const f = CraftTranslateFailure(detail: 'http 500');
      expect(f.detail, 'http 500');
    });

    test('CraftTtsFailure defaults to retry', () {
      const f = CraftTtsFailure();
      expect(f.action, CraftFailureAction.retry);
      expect(f.detail, isNull);
    });

    test('CraftSignInRequiredFailure uses signIn', () {
      const f = CraftSignInRequiredFailure();
      expect(f.action, CraftFailureAction.signIn);
    });

    test('CraftOfflineFailure uses retry', () {
      const f = CraftOfflineFailure();
      expect(f.action, CraftFailureAction.retry);
    });

    test('CraftAsrFailure uses retry', () {
      const f = CraftAsrFailure();
      expect(f.action, CraftFailureAction.retry);
    });

    test('CraftEmptyTranscriptFailure uses retry', () {
      const f = CraftEmptyTranscriptFailure();
      expect(f.action, CraftFailureAction.retry);
    });
  });

  group('CraftFailure.message()', () {
    late AppLocalizations l10n;

    setUpAll(() {
      l10n = AppLocalizationsEn();
    });

    test('every failure maps to a non-empty, non-raw-exception message', () {
      final failures = <CraftFailure>[
        const CraftTranslateFailure(),
        const CraftTtsFailure(),
        const CraftSignInRequiredFailure(),
        const CraftOfflineFailure(),
        const CraftAsrFailure(),
        const CraftEmptyTranscriptFailure(),
        const CraftCreditsFailure(
          CreditsFailure(
            'HTTP 402',
            requiredCredits: 900,
            usedCredits: 800,
            limitCredits: 1000,
          ),
        ),
      ];

      for (final f in failures) {
        final msg = f.message(l10n);
        expect(msg, isNotEmpty, reason: 'failure=$f must have a message');
        expect(msg, isNot(contains('Exception')));
        expect(msg, isNot(contains('Error:')));
      }
    });

    test('CraftCreditsFailure renders the numbered envelope message', () {
      const f = CraftCreditsFailure(
        CreditsFailure(
          'HTTP 402',
          requiredCredits: 900,
          usedCredits: 800,
          limitCredits: 1000,
        ),
      );
      final msg = f.message(l10n);
      expect(msg, contains('900'));
      expect(msg, contains('200'));
      expect(msg, isNot(contains('HTTP 402')));
      expect(f.action, CraftFailureAction.retry);
    });
  });
}
