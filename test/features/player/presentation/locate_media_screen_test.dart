import 'dart:async';

import 'package:cross_file/cross_file.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/features/library/application/library_repository_provider.dart';
import 'package:enjoy_player/features/library/data/library_repository.dart';
import 'package:enjoy_player/features/player/application/open_media_provider.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/domain/open_media_options.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/player/domain/player_launch_request.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/features/library/domain/media.dart';
import 'package:enjoy_player/features/player/domain/media_relocate_exception.dart';
import 'package:enjoy_player/features/player/presentation/locate_media_screen.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';

Widget _wrap(Widget child, {Size size = const Size(420, 900)}) {
  return ProviderScope(
    child: MaterialApp(
      locale: const Locale('en', 'US'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: MediaQuery(
        data: MediaQueryData(size: size),
        child: Scaffold(body: child),
      ),
    ),
  );
}

const _infoVideo = MediaNeedsRelocateException(
  mediaId: 'm-1',
  kind: MediaKind.video,
  title: 'Sample Movie',
  expectedHash: 'abc123',
  expectedSize: 1024 * 1024 * 750,
);

const _infoAudio = MediaNeedsRelocateException(
  mediaId: 'm-2',
  kind: MediaKind.audio,
  title: 'Sample Audiobook',
  expectedHash: 'def456',
  expectedSize: 5 * 1024 * 1024,
);

void main() {
  testWidgets('renders the title and a CTA for video media', (tester) async {
    await tester.pumpWidget(_wrap(const LocateMediaScreen(info: _infoVideo)));
    await tester.pump();
    expect(find.text('Sample Movie'), findsOneWidget);
    expect(find.byIcon(EnjoyIcons.folder), findsOneWidget);
    final ctx = tester.element(find.byType(LocateMediaScreen));
    final l10n = AppLocalizations.of(ctx)!;
    expect(find.text(l10n.mediaLocateChooseFile), findsOneWidget);
  });

  testWidgets('uses the audio-specific extension set when kind=audio', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const LocateMediaScreen(info: _infoAudio)));
    await tester.pump();
    final ctx = tester.element(find.byType(LocateMediaScreen));
    final l10n = AppLocalizations.of(ctx)!;
    expect(find.text(l10n.mediaLocateChooseFile), findsOneWidget);
    expect(find.text('Sample Audiobook'), findsOneWidget);
  });

  testWidgets('renders the "unknown size" subtitle when expectedSize=null', (
    tester,
  ) async {
    const info = MediaNeedsRelocateException(
      mediaId: 'm-3',
      kind: MediaKind.video,
      title: 'Size Missing',
      expectedHash: 'hash',
      expectedSize: null,
    );
    await tester.pumpWidget(_wrap(const LocateMediaScreen(info: info)));
    await tester.pump();
    final ctx = tester.element(find.byType(LocateMediaScreen));
    final l10n = AppLocalizations.of(ctx)!;
    expect(find.text(l10n.mediaLocateSizeUnknown), findsOneWidget);
  });

  testWidgets('formats expected size across B/KB/MB/GB thresholds', (
    tester,
  ) async {
    Future<void> expectSize(int bytes, String expected) async {
      final info = MediaNeedsRelocateException(
        mediaId: 'm-$bytes',
        kind: MediaKind.video,
        title: 'X',
        expectedHash: 'h',
        expectedSize: bytes,
      );
      await tester.pumpWidget(_wrap(LocateMediaScreen(info: info)));
      await tester.pump();
      expect(find.textContaining(expected), findsWidgets);
    }

    await expectSize(500, '500 B');
    await expectSize(2048, 'KB');
    await expectSize(5 * 1024 * 1024, 'MB');
    await expectSize(2 * 1024 * 1024 * 1024, 'GB');
  });

  testWidgets(
    'relocateAndOpenMedia finishes cleanly when calling route unmounts mid-relocation',
    (tester) async {
      final relocateGate = Completer<void>();
      final fakeRepo = _DelayedRelocateRepository(relocateGate);
      final fakePlayer = _RecordingPlayerController();
      var actionBuilds = 0;
      var launchBuilds = 0;
      final showCaller = ValueNotifier<bool>(true);
      addTearDown(showCaller.dispose);

      Future<void>? pending;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mediaLibraryRepositoryProvider.overrideWithValue(fakeRepo),
            playerControllerProvider.overrideWith(() => fakePlayer),
            openMediaActionProvider('m-1').overrideWith((ref) async {
              actionBuilds++;
            }),
            openMediaLaunchProvider(
              const PlayerLaunchRequest(mediaId: 'm-1'),
            ).overrideWith((ref) async {
              launchBuilds++;
            }),
          ],
          child: MaterialApp(
            home: ValueListenableBuilder<bool>(
              valueListenable: showCaller,
              builder: (_, visible, _) => visible
                  ? _RelocateTrigger(
                      onTrigger: (container) {
                        pending = relocateAndOpenMedia(
                          container,
                          'm-1',
                          XFile('/tmp/a.mp4', name: 'a.mp4'),
                        );
                      },
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ),
      );

      final container = ProviderScope.containerOf(
        tester.element(find.byType(_RelocateTrigger)),
        listen: false,
      );
      final actionSub = container.listen(
        openMediaActionProvider('m-1'),
        (_, _) {},
      );
      final launchSub = container.listen(
        openMediaLaunchProvider(const PlayerLaunchRequest(mediaId: 'm-1')),
        (_, _) {},
      );
      addTearDown(actionSub.close);
      addTearDown(launchSub.close);
      await tester.pump();
      expect(actionBuilds, 1);
      expect(launchBuilds, 1);

      await tester.tap(find.byType(ElevatedButton));
      await tester.pump();
      expect(fakeRepo.relocateCalls, 1);

      showCaller.value = false;
      await tester.pump();
      expect(find.byType(_RelocateTrigger), findsNothing);

      relocateGate.complete();
      await pending;
      await tester.pump();

      expect(fakePlayer.events, ['publish:null', 'open:m-1']);
      expect(actionBuilds, 2);
      expect(launchBuilds, 2);
    },
  );
}

class _DelayedRelocateRepository implements MediaLibraryRepository {
  _DelayedRelocateRepository(this._gate);

  final Completer<void> _gate;
  int relocateCalls = 0;

  @override
  Future<void> relocateLocalFile({
    required String mediaId,
    required XFile picked,
  }) async {
    relocateCalls++;
    await _gate.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingPlayerController extends PlayerController {
  final List<String> events = <String>[];

  @override
  PlaybackSession? build() => null;

  @override
  void publishSession(PlaybackSession? next) {
    events.add('publish:${next?.mediaId}');
  }

  @override
  Future<void> openMedia(
    String mediaId, {
    OpenMediaOptions options = OpenMediaOptions.defaults,
  }) async {
    events.add('open:$mediaId');
  }
}

class _RelocateTrigger extends ConsumerWidget {
  const _RelocateTrigger({required this.onTrigger});

  final void Function(ProviderContainer container) onTrigger;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ElevatedButton(
      onPressed: () =>
          onTrigger(ProviderScope.containerOf(context, listen: false)),
      child: const Text('Relocate'),
    );
  }
}
