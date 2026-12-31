import 'dart:async';

import 'package:enjoy_player/core/presentation/share_poster_slot.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/video_row_for_media_provider.dart';
import 'package:enjoy_player/domain/subtitle/transcript_display_readiness.dart';
import 'package:enjoy_player/features/player/application/loop_clip_export_availability.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_more_menu.dart';
import 'package:enjoy_player/features/sync/application/recordings_for_target_provider.dart';
import 'package:enjoy_player/features/transcript/application/all_transcripts_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_display_readiness_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_enrichment_controller.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _mediaId = 'more-menu-media';
final _epoch = DateTime.utc(2026);
const _exportRowKey = ValueKey('player-more-export-loop-clip');

class _Session extends PlayerController {
  @override
  PlaybackSession? build() => PlaybackSession(
    mediaId: _mediaId,
    dexieTargetType: 'Audio',
    mediaType: 'audio',
    mediaTitle: 'More menu',
    durationSeconds: 60,
    currentTimeSeconds: 0,
    currentSegmentIndex: 0,
    language: 'en',
    startedAt: _epoch,
    lastActiveAt: _epoch,
  );
}

Future<(PlayerMoreMenuPanel, List<PlayerMenuChoice>)> _pump(
  WidgetTester tester, {
  required bool exportAvailable,
  bool hasRecordings = false,
  SharePracticePosterOpener? posterOpener,
}) async {
  final choices = <PlayerMenuChoice>[];
  final panel = PlayerMoreMenuPanel(mediaId: _mediaId, onChoose: choices.add);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        playerControllerProvider.overrideWith(_Session.new),
        videoRowForMediaProvider(_mediaId).overrideWith((ref) async => null),
        allTranscriptsForMediaProvider(_mediaId)
            .overrideWith((ref) => Stream.value(const [])),
        transcriptDisplayReadinessForMediaProvider(_mediaId)
            .overrideWithValue(TranscriptDisplayReadiness.empty),
        transcriptEnrichmentControllerProvider(_mediaId)
            .overrideWithValue(const TranscriptEnrichmentState.idle()),
        loopClipExportAvailableProvider(_mediaId)
            .overrideWith((ref) async => exportAvailable),
        if (posterOpener != null)
          sharePracticePosterOpenerProvider.overrideWithValue(posterOpener),
        recordingTimingsForTargetProvider((
          targetType: 'Audio',
          targetId: _mediaId,
        )).overrideWith(
          (ref) => Stream.value(
            hasRecordings
                ? <RecordingTiming>[
                    (
                      referenceStart: 0,
                      referenceDuration: 1000,
                      createdAt: _epoch,
                    ),
                  ]
                : const <RecordingTiming>[],
          ),
        ),
      ],
      child: MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: Center(child: panel)),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (panel, choices);
}

void main() {
  testWidgets(
    'Media group shows the export entry between transcript rows and shortcuts',
    (tester) async {
      await _pump(tester, exportAvailable: true);

      expect(find.text('MEDIA'), findsOneWidget);
      expect(find.text('Export the loop as a clip…'), findsOneWidget);

      final rows = tester
          .widgetList<PlayerMenuRow>(find.byType(PlayerMenuRow))
          .toList();
      final keys = rows.map((r) => r.key).toList();
      expect(keys, contains(const ValueKey('transcript-action-refreshCloud')));
      expect(
        keys.indexOf(const ValueKey('transcript-action-refreshCloud')),
        lessThan(keys.indexOf(_exportRowKey)),
      );
      expect(
        keys.indexOf(_exportRowKey),
        lessThan(keys.indexOf(const ValueKey('player-more-shortcuts'))),
      );
    },
  );

  testWidgets('export entry is enabled when a loop and a direct source exist', (
    tester,
  ) async {
    await _pump(tester, exportAvailable: true);

    final row = tester.widget<PlayerMenuRow>(find.byKey(_exportRowKey));
    expect(row.enabled, isTrue);
  });

  testWidgets(
    'export entry is disabled without an exportable loop and source',
    (tester) async {
      final (_, choices) = await _pump(tester, exportAvailable: false);

      final row = tester.widget<PlayerMenuRow>(find.byKey(_exportRowKey));
      expect(row.enabled, isFalse);

      await tester.tap(find.text('Export the loop as a clip…'));
      await tester.pump();
      expect(choices, isEmpty);
    },
  );

  testWidgets('tapping the enabled export entry chooses the clip export', (
    tester,
  ) async {
    final (_, choices) = await _pump(tester, exportAvailable: true);

    await tester.tap(find.text('Export the loop as a clip…'));
    await tester.pump();
    expect(choices, hasLength(1));
  });

  testWidgets('phone menu hides shortcuts row and sizes rows to 44px', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await _pump(tester, exportAvailable: true);

    expect(find.byKey(const ValueKey('player-more-shortcuts')), findsNothing);
    expect(tester.getSize(find.byKey(_exportRowKey)).height, 44);
  });

  testWidgets('phone menu shows Share poster when recordings exist', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final (_, choices) = await _pump(
      tester,
      exportAvailable: false,
      hasRecordings: true,
      posterOpener: (_, _, {required mediaId}) async {},
    );

    expect(
      find.byKey(const ValueKey('player-more-share-poster')),
      findsOneWidget,
    );
    await tester.tap(find.text('Share poster'));
    await tester.pump();
    expect(choices, hasLength(1));
  });

  testWidgets(
    'showPlayerMoreMenu runs delayed Share poster with caller ref after menu unmounts',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final gate = Completer<void>();
      WidgetRef? callerRef;
      WidgetRef? menuActionRef;
      final providerRead = <String>[];
      final testTagProvider = Provider<String>((_) => 'live-player-ref');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            playerControllerProvider.overrideWith(_Session.new),
            videoRowForMediaProvider(_mediaId)
                .overrideWith((ref) async => null),
            allTranscriptsForMediaProvider(_mediaId)
                .overrideWith((ref) => Stream.value(const [])),
            transcriptDisplayReadinessForMediaProvider(_mediaId)
                .overrideWithValue(TranscriptDisplayReadiness.empty),
            transcriptEnrichmentControllerProvider(_mediaId)
                .overrideWithValue(const TranscriptEnrichmentState.idle()),
            loopClipExportAvailableProvider(_mediaId)
                .overrideWith((ref) async => false),
            sharePracticePosterOpenerProvider.overrideWithValue((
              _,
              ref, {
              required mediaId,
            }) async {
              menuActionRef = ref;
              await gate.future;
              providerRead.add(ref.read(testTagProvider));
            }),
            recordingTimingsForTargetProvider((
              targetType: 'Audio',
              targetId: _mediaId,
            )).overrideWith(
              (ref) => Stream.value(<RecordingTiming>[
                (referenceStart: 0, referenceDuration: 1000, createdAt: _epoch),
              ]),
            ),
          ],
          child: MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => TextButton(
                  onPressed: () {
                    callerRef = ref;
                    unawaited(showPlayerMoreMenu(context, ref, _mediaId));
                  },
                  child: const Text('Open More'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open More'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('player-more-share-poster')));
      await tester.pumpAndSettle();

      expect(find.byType(PlayerMoreMenuPanel), findsNothing);
      expect(menuActionRef, isNotNull);
      expect(identical(menuActionRef, callerRef), isTrue);
      expect(menuActionRef!.context.mounted, isTrue);

      gate.complete();
      await tester.pumpAndSettle();

      expect(providerRead, ['live-player-ref']);
      expect(tester.takeException(), isNull);
    },
  );
}
