import 'dart:io';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/data/api/api_exception.dart';
import 'package:enjoy_player/features/craft/application/craft_failure_mapper.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('craftFailureFromSseError', () {
    test('maps 402 to the credits failure carrying the envelope message', () {
      final failure = craftFailureFromSseError('out of credits', 402);
      expect(failure, isA<CraftCreditsFailure>());
      expect(
        (failure as CraftCreditsFailure).creditsFailure.message,
        'out of credits',
      );
    });

    test('maps a credits keyword to the credits failure without a status', () {
      expect(
        craftFailureFromSseError('Credit limit reached', null),
        isA<CraftCreditsFailure>(),
      );
    });

    test('maps 422 to the empty-transcript failure', () {
      expect(
        craftFailureFromSseError('no speech detected', 422),
        isA<CraftEmptyTranscriptFailure>(),
      );
    });

    test('maps 400 to the empty-transcript failure', () {
      expect(
        craftFailureFromSseError('bad request', 400),
        isA<CraftEmptyTranscriptFailure>(),
      );
    });

    test('maps everything else to the translate failure', () {
      expect(
        craftFailureFromSseError('boom', 500),
        isA<CraftTranslateFailure>(),
      );
      expect(
        craftFailureFromSseError('boom', null),
        isA<CraftTranslateFailure>(),
      );
    });

    test('a non-402 status with a credits keyword still maps to credits', () {
      expect(
        craftFailureFromSseError('credits exhausted upstream', 500),
        isA<CraftCreditsFailure>(),
      );
    });
  });

  group('mapCraftFailure', () {
    test('passes a CreditsFailure through as a CraftCreditsFailure', () {
      final failure = mapCraftFailure(
        const CreditsFailure('envelope', requiredCredits: 5),
        isVoice: false,
      );
      expect(failure, isA<CraftCreditsFailure>());
      expect(
        (failure as CraftCreditsFailure).creditsFailure.requiredCredits,
        5,
      );
    });

    test('maps an ApiException 402 through the worker envelope', () {
      final failure = mapCraftFailure(
        const ApiException(message: 'payment required', statusCode: 402),
        isVoice: true,
      );
      expect(failure, isA<CraftCreditsFailure>());
      expect(
        (failure as CraftCreditsFailure).creditsFailure.message,
        'payment required',
      );
    });

    test('maps SocketException to the offline failure', () {
      expect(
        mapCraftFailure(
          const SocketException('no route to host'),
          isVoice: false,
        ),
        isA<CraftOfflineFailure>(),
      );
    });

    test('maps an ApiException 401 to the sign-in failure', () {
      expect(
        mapCraftFailure(
          const ApiException(message: 'token expired', statusCode: 401),
          isVoice: false,
        ),
        isA<CraftSignInRequiredFailure>(),
      );
    });

    test('falls back to the ASR failure for voice input', () {
      expect(
        mapCraftFailure(const ApiException(message: 'asr down'), isVoice: true),
        isA<CraftAsrFailure>(),
      );
    });

    test('falls back to the translate failure for text input', () {
      expect(
        mapCraftFailure(StateError('kaboom'), isVoice: false),
        isA<CraftTranslateFailure>(),
      );
    });
  });
}
