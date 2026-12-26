import 'package:enjoy_player/core/platform/linux_desktop_bridge.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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

        const snap = LinuxMprisMetadata(
          status: 'Playing',
          title: 'Demo Video',
          mediaId: 'vid-1',
          durationUs: 120500000,
          artUrl: 'https://example.com/thumb.jpg',
          canNavigate: true,
        );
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
