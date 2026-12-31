import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/media_card.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/library/domain/media.dart';
import 'package:enjoy_player/features/library/domain/media_thumbnail.dart';
import 'package:enjoy_player/features/library/domain/practice_resume.dart';
import 'package:enjoy_player/features/library/presentation/continue_practice_card.dart';
import 'package:enjoy_player/features/player/application/local_thumbnail_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/temp_dir_cleanup.dart';

const _png1x1Base64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

Media _mediaWithThumbnail(String thumbnailPath) {
  final ts = DateTime.utc(2026, 10, 1);
  return Media(
    id: 'm1',
    kind: MediaKind.video,
    title: 'A quite long practice title for the hero card layout',
    sourceUri: 'file:///m1',
    durationMs: 1900000,
    language: 'en-US',
    contentHash: 'm1',
    fileSize: 1,
    createdAt: ts,
    updatedAt: ts,
    provider: 'local',
    thumbnailPath: thumbnailPath,
  );
}

Future<void> _pumpHero(WidgetTester tester, File thumbnail) async {
  final media = _mediaWithThumbnail(thumbnail.path);
  final resume = PracticeResume(
    media: media,
    positionMs: 42000,
    echoActive: false,
    lastActiveAt: DateTime.utc(2026, 10, 1),
    sessionId: 's1',
  );
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF003366));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        transcriptLinesForMediaProvider(media.id)
            .overrideWith((ref) => Stream.value(const <TranscriptLine>[])),
        localThumbnailFileProvider(localThumbnailPathForMedia(media))
            .overrideWith((ref) async => thumbnail),
      ],
      child: MaterialApp(
        theme: ThemeData(
          colorScheme: scheme,
          extensions: [EnjoyThemeTokens.build(scheme)],
        ),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Center(
          child: SizedBox(
            width: 700,
            child: IntrinsicHeight(child: ContinuePracticeCard(resume: resume)),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pumpAndSettle();
}

class _CountingLines extends ListBase<TranscriptLine> {
  int reads = 0;

  @override
  int get length => 10000;

  @override
  TranscriptLine operator [](int index) {
    reads++;
    return TranscriptLine(text: '', startMs: index * 1000, durationMs: 500);
  }

  @override
  set length(int value) => throw UnsupportedError('read only');

  @override
  void operator []=(int index, TranscriptLine value) =>
      throw UnsupportedError('read only');
}

void main() {
  test('resume quote follows the last started cue across gaps and ties', () {
    const lines = [
      TranscriptLine(text: 'a', startMs: 100, durationMs: 3000),
      TranscriptLine(text: 'b', startMs: 1001, durationMs: 500),
      TranscriptLine(text: 'c', startMs: 1001, durationMs: 100),
      TranscriptLine(text: 'd', startMs: 4000, durationMs: 100),
    ];
    expect(resumeLineIndex([], 0), isNull);
    expect(resumeLineIndex(lines, 0), 0);
    expect(resumeLineIndex(lines, 1000), 0);
    expect(resumeLineIndex(lines, 1001), 2);
    expect(resumeLineIndex(lines, 3500), 2);
    expect(resumeLineIndex(lines, 5000), 3);
  });

  test('resume quote probes at most 14 of 10,000 cues', () {
    final lines = _CountingLines();
    expect(resumeLineIndex(lines, 8765432), 8765);
    expect(lines.reads, lessThanOrEqualTo(14));
  });

  late Directory tmp;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('hero_thumb');
  });

  tearDown(() {
    deleteTempDir(tmp);
  });

  testWidgets('thumbnail images never carry infinite layout sizes', (
    tester,
  ) async {
    final thumbnail = File('${tmp.path}/thumb.png');
    thumbnail.writeAsBytesSync(base64Decode(_png1x1Base64), flush: true);
    await _pumpHero(tester, thumbnail);

    final images = tester.widgetList<Image>(
      find.byType(Image, skipOffstage: false),
    );
    expect(images, isNotEmpty);
    for (final image in images) {
      expect(image.width, isNot(double.infinity));
      expect(image.height, isNot(double.infinity));
    }
  });

  testWidgets('hero under IntrinsicHeight mounts exception-free', (
    tester,
  ) async {
    final thumbnail = File('${tmp.path}/thumb.png');
    thumbnail.writeAsBytesSync(base64Decode(_png1x1Base64), flush: true);
    await _pumpHero(tester, thumbnail);

    expect(tester.takeException(), isNull);
    final box = tester.renderObject<RenderBox>(
      find.byType(ContinuePracticeCard),
    );
    expect(box.size.height.isFinite, isTrue);
    expect(box.size.height, greaterThanOrEqualTo(230));
    expect(find.byType(MediaCardThumbnail), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('continue-cover-scrim')),
      findsOneWidget,
    );
  });

  testWidgets('proportional cover width clamps between 200 and 300', (
    tester,
  ) async {
    final thumbnail = File('${tmp.path}/thumb.png');
    thumbnail.writeAsBytesSync(base64Decode(_png1x1Base64), flush: true);
    final media = _mediaWithThumbnail(thumbnail.path);
    final resume = PracticeResume(
      media: media,
      positionMs: 42000,
      echoActive: false,
      lastActiveAt: DateTime.utc(2026, 10, 1),
      sessionId: 's1',
    );
    final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF003366));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          transcriptLinesForMediaProvider(media.id)
              .overrideWith((ref) => Stream.value(const <TranscriptLine>[])),
          localThumbnailFileProvider(localThumbnailPathForMedia(media))
              .overrideWith((ref) async => thumbnail),
        ],
        child: MaterialApp(
          theme: ThemeData(
            colorScheme: scheme,
            extensions: [EnjoyThemeTokens.build(scheme)],
          ),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Center(
            child: SizedBox(
              width: 540,
              child: ContinuePracticeCard(resume: resume, availableWidth: 540),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final thumbSize = tester.getSize(find.byType(MediaCardThumbnail));
    expect(thumbSize.width, closeTo(540 * 0.42, 0.5));
  });
}
