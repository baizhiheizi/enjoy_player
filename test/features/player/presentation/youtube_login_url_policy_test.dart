import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/features/player/presentation/youtube_login_screen.dart';

void main() {
  group('isAllowedYoutubeLoginUrl', () {
    test(
      'allows exact and subdomain HTTPS hosts for YouTube and Google OAuth',
      () {
        const allowed = [
          'https://accounts.google.com/ServiceLogin?service=youtube',
          'https://accounts.google.co.jp/v3/signin/identifier',
          'https://accounts.google.com.br/ServiceLogin',
          'https://youtube.com/',
          'https://www.youtube.com/signin',
          'https://m.youtube.com/',
          'https://ssl.gstatic.com/accounts/ui/logo.png',
          'https://oauth2.googleapis.com/token',
        ];
        for (final url in allowed) {
          expect(isAllowedYoutubeLoginUrl(url), isTrue, reason: url);
        }
      },
    );

    test('rejects substring bypasses, non-HTTPS schemes, and empty URLs', () {
      const blocked = [
        '',
        'https://attacker.example/?next=google.com',
        'https://attacker.example/youtube.com',
        'https://notyoutube.com/login',
        'https://accounts.google.attacker.com/login',
        'https://accounts.google.evil.org/signin',
        'http://accounts.google.com/ServiceLogin',
        'javascript:alert(1)//google.com',
        'about:blank',
      ];
      for (final url in blocked) {
        expect(isAllowedYoutubeLoginUrl(url), isFalse, reason: url);
      }
    });
  });
}
