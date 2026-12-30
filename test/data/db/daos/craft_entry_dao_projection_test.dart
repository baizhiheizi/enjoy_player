import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

CraftEntryRow _craftRow({
  required String id,
  String highlightsJson = '[]',
  String audioVariantsJson = '{}',
  String? alignmentJson,
  String? lastAssessmentJson,
  DateTime? deletedAt,
  DateTime? createdAt,
}) {
  final ts = createdAt ?? DateTime.utc(2026, 6, 1);
  return CraftEntryRow(
    id: id,
    inputKind: 'text',
    inputMode: 'native_or_mixed',
    sourceText: 'source',
    rawSourceText: null,
    contextNote: null,
    reRewriteWaiverAvailable: false,
    sourceLanguage: 'zh',
    targetLanguage: 'en-US',
    nativeLanguage: 'zh',
    naturalText: 'natural text',
    conciseText: 'concise',
    formalText: 'formal',
    activeVariant: 'natural',
    highlightsJson: highlightsJson,
    tip: null,
    voice: null,
    audioVariantsJson: audioVariantsJson,
    alignmentJson: alignmentJson,
    bestPronunciationScore: null,
    practiceCount: 0,
    lastAssessmentJson: lastAssessmentJson,
    lastAssessmentVariant: null,
    lastTakePath: null,
    contextRefJson: '{}',
    deletedAt: deletedAt,
    syncStatus: 'synced',
    serverUpdatedAt: ts,
    createdAt: ts,
    updatedAt: ts,
  );
}

RecordingRow _recordingRow({
  required String id,
  int referenceStart = 0,
  int referenceDuration = 1000,
  String? assessmentJson,
  int? pronunciationScore,
  DateTime? createdAt,
}) {
  final ts = createdAt ?? DateTime.utc(2026, 6, 1);
  return RecordingRow(
    id: id,
    targetType: 'Video',
    targetId: 'v-1',
    referenceStart: referenceStart,
    referenceDuration: referenceDuration,
    referenceText: 'hello world',
    language: 'en',
    duration: 500,
    md5: null,
    audioUrl: null,
    pronunciationScore: pronunciationScore,
    assessmentJson: assessmentJson,
    localPath: null,
    syncStatus: 'local',
    serverUpdatedAt: null,
    createdAt: ts,
    updatedAt: ts,
  );
}

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  group('CraftEntryDao.watchActiveEntrySummaries', () {
    test(
      'projects metadata and blob flags while skipping tombstones',
      () async {
        await db.craftEntryDao.insertRow(
          _craftRow(
            id: 'live',
            highlightsJson: '[{"phrase":"hi"}]',
            audioVariantsJson: '{"natural:v:100":{"audioUrl":"https://a"}}',
            alignmentJson: '[{"word":"hi"}]',
            lastAssessmentJson: '{"NBest":[]}',
          ),
        );
        await db.craftEntryDao.insertRow(
          _craftRow(id: 'dead', deletedAt: DateTime.utc(2026, 6, 2)),
        );

        final items = await db.craftEntryDao.watchActiveEntrySummaries().first;
        expect(items, hasLength(1));
        final item = items.single;
        expect(item.id, 'live');
        expect(item.hasHighlights, isTrue);
        expect(item.hasAudioVariants, isTrue);
        expect(item.hasAlignment, isTrue);
        expect(item.hasAssessment, isTrue);
      },
    );

    test(
      'dedupes when only blob content changes while staying non-empty',
      () async {
        await db.craftEntryDao.insertRow(
          _craftRow(id: 'e1', alignmentJson: '[{"word":"a"}]'),
        );
        final emissions = <List<CraftEntrySummary>>[];
        final sub = db.craftEntryDao.watchActiveEntrySummaries().listen(
          emissions.add,
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
        final baseline = emissions.length;
        expect(baseline, greaterThanOrEqualTo(1));

        await db.craftEntryDao.updateAlignmentJson('e1', '[{"word":"b"}]');
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(emissions.length, baseline);

        await db.craftEntryDao.updateAlignmentJson('e1', null);
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(emissions.length, greaterThan(baseline));
        expect(emissions.last.single.hasAlignment, isFalse);

        await sub.cancel();
      },
    );
  });

  group('RecordingDao summary watches', () {
    test(
      'watchSummariesByTarget and watchSummariesByEchoRegion expose hasAssessment and dedupe blob edits',
      () async {
        await db.recordingDao.insertRow(
          _recordingRow(
            id: 'r1',
            assessmentJson: '{"NBest":[]}',
            pronunciationScore: 80,
          ),
        );

        final targetEmissions = <List<RecordingSummary>>[];
        final regionEmissions = <List<RecordingSummary>>[];
        final subTarget = db.recordingDao
            .watchSummariesByTarget('Video', 'v-1')
            .listen(targetEmissions.add);
        final subRegion = db.recordingDao
            .watchSummariesByEchoRegion(
              targetType: 'Video',
              targetId: 'v-1',
              language: 'en',
              echoStartMs: 0,
              echoEndMs: 2000,
            )
            .listen(regionEmissions.add);

        await Future<void>.delayed(const Duration(milliseconds: 50));
        final targetBase = targetEmissions.length;
        final regionBase = regionEmissions.length;
        expect(targetEmissions.last.single.hasAssessment, isTrue);
        expect(regionEmissions.last.single.hasAssessment, isTrue);

        await db.recordingDao.updateAssessment(
          id: 'r1',
          pronunciationScore: 80,
          assessmentJson: '{"NBest":[{"Display":"updated"}]}',
          updatedAt: DateTime.utc(2026, 6, 1),
        );
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(targetEmissions.length, targetBase);
        expect(regionEmissions.length, regionBase);

        await db.recordingDao.updateAssessment(
          id: 'r1',
          pronunciationScore: 95,
          assessmentJson: '{"NBest":[{"Display":"updated"}]}',
          updatedAt: DateTime.utc(2026, 6, 1),
        );
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(targetEmissions.length, greaterThan(targetBase));
        expect(regionEmissions.length, greaterThan(regionBase));
        expect(targetEmissions.last.single.pronunciationScore, 95);

        await subTarget.cancel();
        await subRegion.cancel();
      },
    );
  });
}
