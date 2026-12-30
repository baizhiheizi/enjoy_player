import 'package:enjoy_player/core/logging/log_redaction.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('redactLogLine', () {
    test('redacts Authorization header', () {
      expect(
        redactLogLine('request Authorization: Bearer secret-token-abc'),
        'request Authorization: [REDACTED]',
      );
    });

    test('redacts bearer tokens in message body', () {
      expect(
        redactLogLine('failed with Bearer eyJhbGciOiJIUzI1NiJ9.payload'),
        'failed with Bearer [REDACTED]',
      );
    });

    test('redacts cookie-like pairs', () {
      expect(
        redactLogLine('cookie SID=abc123; SAPISID=xyz789'),
        'cookie SID=[REDACTED]; SAPISID=[REDACTED]',
      );
    });

    test('shortens long Windows absolute paths', () {
      const path =
          r'C:\Users\alice\AppData\Roaming\Enjoy\Enjoy Player\logs\enjoy-player.log';
      final out = redactLogLine('wrote to $path');
      expect(out, contains('.../enjoy-player.log'));
      expect(out, isNot(contains(r'C:\Users\alice')));
    });

    test('shortens long POSIX absolute paths', () {
      const path =
          '/Users/alice/Library/Application Support/Enjoy/logs/out.log';
      final out = redactLogLine('path=$path');
      expect(out, contains('.../out.log'));
      expect(out, isNot(contains('/Users/alice/Library')));
    });

    test('redacts sensitive headers and fields', () {
      expect(redactLogLine('x-api-key: secret-123'), 'x-api-key: [REDACTED]');
      expect(
        redactLogLine('Ocp-Apim-Subscription-Key: azure-secret'),
        'Ocp-Apim-Subscription-Key: [REDACTED]',
      );
      expect(
        redactLogLine('api-key: key-abc api_key=key_def'),
        'api-key: [REDACTED] api_key=[REDACTED]',
      );
      expect(
        redactLogLine('{"access_token": "tok1", "refresh_token": "tok2"}'),
        '{"access_token": "[REDACTED]", "refresh_token": "[REDACTED]"}',
      );
    });

    test('redacts known API key token prefixes', () {
      expect(
        redactLogLine(
          'keys sk-proj-abc123456 sk-ant-api03-xyz987 AIzaSyFakeKey12345',
        ),
        'keys [REDACTED] [REDACTED] [REDACTED]',
      );
    });

    test('redacts query-string secrets', () {
      expect(
        redactLogLine(
          'https://example.com/cb?key=k1&token=t1&code=c1&access_token=a1&refresh_token=r1&state=keep',
        ),
        'https://example.com/cb?key=[REDACTED]&token=[REDACTED]&code=[REDACTED]&access_token=[REDACTED]&refresh_token=[REDACTED]&state=keep',
      );
    });

    test('redacts proxy URL credentials', () {
      expect(
        redactLogLine('http://alice:s3cr3t@proxy.example:8080/path'),
        'http://[REDACTED]@proxy.example:8080/path',
      );
      expect(
        redactLogLine('PROXY alice:s3cr3t@127.0.0.1:7890'),
        'PROXY [REDACTED]@127.0.0.1:7890',
      );
      expect(
        redactLogLine('proxy=alice:s3cr3t@proxy.example:8080'),
        'proxy=[REDACTED]@proxy.example:8080',
      );
    });

    test('redacts standalone JWTs', () {
      final jwt = <String>[
        'eyJ${'a' * 12}',
        'eyJ${'b' * 12}',
        'c' * 12,
      ].join('.');
      expect(redactLogLine('jwt=$jwt'), 'jwt=[REDACTED]');
    });

    test('redacts emails without mangling non-email tokens', () {
      expect(
        redactLogLine('user alice.smith@example.com pkg@1.2.3 foo@localhost'),
        'user [REDACTED] pkg@1.2.3 foo@localhost',
      );
    });
  });
}
