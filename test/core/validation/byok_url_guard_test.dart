import 'package:enjoy_player/core/validation/byok_url_guard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('isByokBaseUrlAllowed', () {
    test('accepts public HTTPS endpoints and public IPs', () {
      expect(isByokBaseUrlAllowed('https://api.openai.com/v1'), isTrue);
      expect(isByokBaseUrlAllowed('https://api.deepseek.com/v1'), isTrue);
      expect(
        isByokBaseUrlAllowed(
          'https://my-resource.openai.azure.com/openai/deployments/foo',
        ),
        isTrue,
      );
      expect(isByokBaseUrlAllowed('https://1.1.1.1/v1'), isTrue);
      expect(isByokBaseUrlAllowed('https://100.128.0.1/v1'), isTrue);
      expect(isByokBaseUrlAllowed('https://172.32.0.1/v1'), isTrue);
      expect(isByokBaseUrlAllowed('https://[2606:4700:4700::1111]/v1'), isTrue);
    });

    test('rejects non-HTTPS schemes', () {
      expect(isByokBaseUrlAllowed('http://api.openai.com/v1'), isFalse);
    });

    test('rejects localhost and loopback', () {
      expect(isByokBaseUrlAllowed('https://localhost:8080/v1'), isFalse);
      expect(isByokBaseUrlAllowed('https://localhost./v1'), isFalse);
      expect(isByokBaseUrlAllowed('https://sub.localhost/v1'), isFalse);
      expect(isByokBaseUrlAllowed('https://127.0.0.1/v1'), isFalse);
      expect(isByokBaseUrlAllowed('https://127.5.6.7/v1'), isFalse);
      expect(isByokBaseUrlAllowed('https://[::1]/v1'), isFalse);
    });

    test('rejects unspecified, link-local, CGNAT, and private IPv4 ranges', () {
      expect(isByokBaseUrlAllowed('https://0.0.0.0/v1'), isFalse);
      expect(isByokBaseUrlAllowed('https://0.1.2.3/v1'), isFalse);
      expect(isByokBaseUrlAllowed('https://10.0.0.1/v1'), isFalse);
      expect(isByokBaseUrlAllowed('https://100.64.0.1/v1'), isFalse);
      expect(isByokBaseUrlAllowed('https://100.127.255.254/v1'), isFalse);
      expect(isByokBaseUrlAllowed('https://169.254.169.254/latest'), isFalse);
      expect(isByokBaseUrlAllowed('https://172.16.0.1/v1'), isFalse);
      expect(isByokBaseUrlAllowed('https://172.31.255.254/v1'), isFalse);
      expect(isByokBaseUrlAllowed('https://192.168.1.5/v1'), isFalse);
    });

    test('rejects unspecified, ULA, link-local, and IPv4-mapped IPv6', () {
      expect(isByokBaseUrlAllowed('https://[::]/v1'), isFalse);
      expect(isByokBaseUrlAllowed('https://[fc00::1]/v1'), isFalse);
      expect(isByokBaseUrlAllowed('https://[fd12:3456::1]/v1'), isFalse);
      expect(isByokBaseUrlAllowed('https://[fe80::1]/v1'), isFalse);
      expect(isByokBaseUrlAllowed('https://[::ffff:127.0.0.1]/v1'), isFalse);
      expect(
        isByokBaseUrlAllowed('https://[::ffff:169.254.169.254]/v1'),
        isFalse,
      );
      expect(isByokBaseUrlAllowed('https://[::ffff:10.0.0.1]/v1'), isFalse);
      expect(isByokBaseUrlAllowed('https://[::ffff:172.16.0.1]/v1'), isFalse);
      expect(isByokBaseUrlAllowed('https://[::ffff:192.168.1.1]/v1'), isFalse);
      expect(isByokBaseUrlAllowed('https://[::ffff:100.64.0.1]/v1'), isFalse);
      expect(isByokBaseUrlAllowed('https://[::ffff:0.0.0.0]/v1'), isFalse);
    });

    test('rejects empty and unparseable URLs', () {
      expect(isByokBaseUrlAllowed(''), isFalse);
      expect(isByokBaseUrlAllowed('not-a-url'), isFalse);
    });
  });
}
