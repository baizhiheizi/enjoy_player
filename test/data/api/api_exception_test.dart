import 'package:enjoy_player/data/api/api_exception.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('isDuplicateEntity matches postgres unique violation text', () {
    const e = ApiException(
      message: 'HTTP 422',
      statusCode: 422,
      body: {
        'errors': [
          'PG::UniqueViolation: ERROR: duplicate key value violates unique constraint "videos_pkey"\nDETAIL: Key (id)=(5fb39bd1-8b7b-5fda-9d5f-8850dfca1042) already exists.',
        ],
      },
    );

    expect(e.isDuplicateEntity, isTrue);
  });

  test('isDuplicateEntity ignores unrelated client errors', () {
    const e = ApiException(
      message: 'HTTP 422',
      statusCode: 422,
      body: {
        'errors': ['title cannot be blank'],
      },
    );

    expect(e.isDuplicateEntity, isFalse);
  });

  test('toString omits raw body payload', () {
    const withBody = ApiException(
      message: 'HTTP 500',
      statusCode: 500,
      body: {'secret': 'sk-live-do-not-log', 'email': 'alice@example.com'},
    );
    const withoutBody = ApiException(message: 'Offline', statusCode: 503);

    expect(withBody.toString(), 'ApiException(500): HTTP 500 [body omitted]');
    expect(withBody.toString(), isNot(contains('sk-live-do-not-log')));
    expect(withBody.toString(), isNot(contains('alice@example.com')));
    expect(withoutBody.toString(), 'ApiException(503): Offline');
  });
}
