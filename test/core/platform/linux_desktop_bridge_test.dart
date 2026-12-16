import 'package:enjoy_player/core/platform/linux_desktop_bridge.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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

  group('LinuxDesktopBridge', () {
    test(
      'deduplicates idle inhibit and MPRIS updates over method channel',
      () async {
        const channel = MethodChannel('test/linux_desktop_bridge');
        final calls = <MethodCall>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              calls.add(call);
              return null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null);
        });

        final bridge = LinuxDesktopBridge(
          channel: channel,
          isLinuxOverride: true,
        );

        await bridge.setIdleInhibit(inhibit: true, reason: 'Playing Video');
        await bridge.setIdleInhibit(inhibit: true, reason: 'Playing Video');
        await bridge.setIdleInhibit(inhibit: false, reason: 'Paused');

        final snap = buildMprisMetadata(isPlaying: true, chrome: videoChrome);
        await bridge.updateMpris(snap);
        await bridge.updateMpris(snap);

        expect(calls.map((c) => c.method).toList(), [
          'setIdleInhibit',
          'setIdleInhibit',
          'updateMpris',
        ]);
      },
    );

    test('dispatches incoming mprisCommand calls to handler', () async {
      const channel = MethodChannel('test/linux_desktop_bridge_cmd');
      final bridge = LinuxDesktopBridge(
        channel: channel,
        isLinuxOverride: true,
      );
      final received = <String>[];
      bridge.setMprisCommandHandler((cmd) async {
        received.add(cmd);
      });
      addTearDown(() => bridge.setMprisCommandHandler(null));

      final bytes = const StandardMethodCodec().encodeMethodCall(
        const MethodCall('mprisCommand', 'playPause'),
      );
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(channel.name, bytes, (_) {});

      expect(received, ['playPause']);
    });

    test('swallows MissingPluginException cleanly', () async {
      const channel = MethodChannel('test/linux_desktop_missing');
      final bridge = LinuxDesktopBridge(
        channel: channel,
        isLinuxOverride: true,
      );

      await bridge.setIdleInhibit(inhibit: true, reason: 'Playing');
      await bridge.updateMpris(LinuxMprisMetadata.stopped);
    });
  });
}
