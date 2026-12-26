import 'package:enjoy_player/core/platform/linux_desktop_bridge.dart';
import 'package:enjoy_player/features/player/application/linux_desktop_player_integration.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const videoChrome = (
    mediaId: 'vid-1',
    dexieTargetType: 'Video',
    mediaType: 'video',
    mediaTitle: 'Demo Video',
    thumbnailUrl: 'https://example.com/thumb.jpg',
    durationSeconds: 120.5,
    language: 'en',
  );

  const audioChrome = (
    mediaId: 'aud-1',
    dexieTargetType: 'Audio',
    mediaType: 'audio',
    mediaTitle: 'Demo Audio',
    thumbnailUrl: null,
    durationSeconds: 45.0,
    language: 'en',
  );

  group('shouldInhibitScreenSaver', () {
    test('inhibits only during active video playback', () {
      expect(
        shouldInhibitScreenSaver(isPlaying: true, chrome: videoChrome),
        isTrue,
      );
      expect(
        shouldInhibitScreenSaver(isPlaying: false, chrome: videoChrome),
        isFalse,
      );
      expect(
        shouldInhibitScreenSaver(isPlaying: true, chrome: audioChrome),
        isFalse,
      );
      expect(shouldInhibitScreenSaver(isPlaying: true, chrome: null), isFalse);
    });
  });

  group('buildMprisMetadata', () {
    test(
      'maps stopped, playing, and paused states with microsecond length',
      () {
        expect(
          buildMprisMetadata(isPlaying: false, chrome: null),
          LinuxMprisMetadata.stopped,
        );

        final playing = buildMprisMetadata(
          isPlaying: true,
          chrome: videoChrome,
        );
        expect(playing.status, 'Playing');
        expect(playing.title, 'Demo Video');
        expect(playing.mediaId, 'vid-1');
        expect(playing.durationUs, 120500000);
        expect(playing.artUrl, 'https://example.com/thumb.jpg');
        expect(playing.canNavigate, isTrue);

        final paused = buildMprisMetadata(
          isPlaying: false,
          chrome: audioChrome,
        );
        expect(paused.status, 'Paused');
        expect(paused.durationUs, 45000000);
        expect(paused.artUrl, isNull);
        expect(paused.canNavigate, isTrue);
      },
    );
  });
}
