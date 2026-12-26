import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/features/update/data/checksum_verifier.dart';

void main() {
  test('normalizeSha256Hex rejects invalid hex', () {
    expect(normalizeSha256Hex('not-hex'), isNull);
    expect(normalizeSha256Hex('a' * 64), isNotNull);
  });
}
