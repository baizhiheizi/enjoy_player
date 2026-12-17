import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/transcript/data/transcript_primary_selector.dart';
import 'package:flutter_test/flutter_test.dart';

TranscriptRow _row({
  required String id,
  required String source,
  required String language,
  required DateTime createdAt,
  String mediaId = 'm1',
}) {
  return TranscriptRow(
    id: id,
    targetType: 'Video',
    targetId: mediaId,
    language: language,
    source: source,
    timelineJson: '[]',
    referenceId: null,
    label: id,
    trackIndex: null,
    syncStatus: null,
    serverUpdatedAt: null,
    createdAt: createdAt,
    updatedAt: createdAt,
  );
}

void main() {
  group('transcript_primary_selector', () {
    late AppDatabase db;
    final base = DateTime.utc(2026);

    setUp(() {
      db = AppDatabase(executor: NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test('selectPrimaryTranscriptRow ranks source priority then createdAt', () {
      final rows = [
        _row(
          id: 'u2',
          source: 'user',
          language: 'en',
          createdAt: base.add(const Duration(seconds: 2)),
        ),
        _row(
          id: 'ai',
          source: 'ai',
          language: 'en',
          createdAt: base.add(const Duration(seconds: 3)),
        ),
        _row(
          id: 'auto',
          source: 'auto',
          language: 'en',
          createdAt: base.add(const Duration(seconds: 4)),
        ),
        _row(
          id: 'official-later',
          source: 'official',
          language: 'en',
          createdAt: base.add(const Duration(seconds: 5)),
        ),
        _row(
          id: 'official-first',
          source: 'official',
          language: 'en',
          createdAt: base,
        ),
      ];

      expect(selectPrimaryTranscriptRow(rows: rows)?.id, 'official-first');
      expect(selectPrimaryTranscriptRow(rows: const []), isNull);
    });

    test(
      'selectAndAssignPrimaryTranscript assigns preferredTrackId when absent and preserves existing',
      () async {
        await db.transcriptDao.upsert(
          _row(
            id: 'tr-official',
            source: 'official',
            language: 'en',
            createdAt: base,
          ),
        );
        await db.transcriptDao.upsert(
          _row(
            id: 'tr-imported',
            source: 'user',
            language: 'en',
            createdAt: base.add(const Duration(seconds: 1)),
          ),
        );

        final first = await selectAndAssignPrimaryTranscript(
          db,
          targetType: 'Video',
          mediaId: 'm1',
          preferredTrackId: 'tr-imported',
        );
        expect(first.row?.id, 'tr-imported');
        expect(first.changed, isTrue);

        final second = await selectAndAssignPrimaryTranscript(
          db,
          targetType: 'Video',
          mediaId: 'm1',
          preferredTrackId: 'tr-official',
        );
        expect(second.row?.id, 'tr-imported');
        expect(second.changed, isFalse);
      },
    );

    test(
      'selectAndAssignPrimaryTranscript upgrades only when canUpgradeCurrentPrimary permits',
      () async {
        await db.transcriptDao.upsert(
          _row(
            id: 'tr-en',
            source: 'official',
            language: 'en',
            createdAt: base,
          ),
        );
        await db.transcriptDao.upsert(
          _row(
            id: 'tr-es',
            source: 'official',
            language: 'es',
            createdAt: base.add(const Duration(seconds: 1)),
          ),
        );
        await db.echoSessionDao.updatePrimaryTranscriptForTarget(
          'Video',
          'm1',
          'tr-en',
        );

        final preserved = await selectAndAssignPrimaryTranscript(
          db,
          targetType: 'Video',
          mediaId: 'm1',
          preferredLanguage: 'es-ES',
          canUpgradeCurrentPrimary: () async => false,
        );
        expect(preserved.row?.id, 'tr-en');
        expect(preserved.changed, isFalse);

        final upgraded = await selectAndAssignPrimaryTranscript(
          db,
          targetType: 'Video',
          mediaId: 'm1',
          preferredLanguage: 'es-ES',
          canUpgradeCurrentPrimary: () async => true,
        );
        expect(upgraded.row?.id, 'tr-es');
        expect(upgraded.changed, isTrue);
      },
    );

    test(
      'selectAndAssignPrimaryTranscript prefers video language then learning language',
      () async {
        await db.transcriptDao.upsert(
          _row(
            id: 'tr-fr',
            source: 'official',
            language: 'fr',
            createdAt: base,
          ),
        );
        await db.transcriptDao.upsert(
          _row(
            id: 'tr-ja',
            source: 'auto',
            language: 'ja',
            createdAt: base.add(const Duration(seconds: 1)),
          ),
        );

        final byLearning = await selectAndAssignPrimaryTranscript(
          db,
          targetType: 'Video',
          mediaId: 'm1',
          preferredLanguage: 'es-ES',
          fallbackLanguage: 'ja-JP',
        );
        expect(byLearning.row?.id, 'tr-ja');
        expect(byLearning.changed, isTrue);
      },
    );
  });
}
