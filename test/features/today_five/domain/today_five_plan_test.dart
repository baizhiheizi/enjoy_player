import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/sample/domain/starter_sample.dart';
import 'package:enjoy_player/features/today_five/domain/today_five_plan.dart';
import 'package:flutter_test/flutter_test.dart';

CraftEntryRow _craft({
  required String id,
  required String text,
  required DateTime createdAt,
  int practiceCount = 0,
  double? bestScore,
  DateTime? deletedAt,
}) => CraftEntryRow(
  id: id,
  inputKind: 'text',
  inputMode: 'native_or_mixed',
  sourceText: 'src-$id',
  reRewriteWaiverAvailable: false,
  sourceLanguage: 'zh-CN',
  targetLanguage: 'en-US',
  nativeLanguage: 'zh-CN',
  naturalText: text,
  conciseText: '',
  formalText: '',
  activeVariant: 'natural',
  highlightsJson: '[]',
  tip: null,
  voice: null,
  audioVariantsJson: '{}',
  alignmentJson: null,
  bestPronunciationScore: bestScore,
  practiceCount: practiceCount,
  lastAssessmentJson: null,
  lastAssessmentVariant: null,
  lastTakePath: null,
  contextRefJson: '{}',
  deletedAt: deletedAt,
  syncStatus: 'synced',
  serverUpdatedAt: null,
  createdAt: createdAt,
  updatedAt: createdAt,
);

RecordingRow _recording({
  required String id,
  required String text,
  required int score,
  required DateTime createdAt,
  String targetId = 'media-1',
}) => RecordingRow(
  id: id,
  targetType: 'Audio',
  targetId: targetId,
  referenceStart: 1000,
  referenceDuration: 2000,
  referenceText: text,
  language: 'en-US',
  duration: 2000,
  md5: null,
  audioUrl: null,
  pronunciationScore: score,
  assessmentJson: null,
  localPath: null,
  syncStatus: 'local',
  serverUpdatedAt: null,
  createdAt: createdAt,
  updatedAt: createdAt,
);

VocabularyContextRow _context({
  required String id,
  required String text,
  required DateTime createdAt,
}) => VocabularyContextRow(
  id: id,
  vocabularyItemId: 'v-$id',
  contextText: text,
  sourceType: 'Audio',
  sourceId: 'audio-1',
  locatorJson: '{"startMs": 2000, "durationMs": 3000}',
  explanation: 'Saved note',
  syncStatus: 'synced',
  serverUpdatedAt: null,
  createdAt: createdAt,
  updatedAt: createdAt,
);

const _sample = StarterSampleManifest(
  schemaVersion: 1,
  id: 'sample-v1',
  title: 'Starter',
  titleZh: '样片',
  description: '',
  descriptionZh: '',
  language: 'en-US',
  translationLanguage: 'zh-CN',
  license: 'CC0-1.0',
  mediaKind: 'audio',
  audioAsset: 'assets/sample/starter_sample.mp3',
  audioUrl: '/sample/starter_sample.mp3',
  durationMs: 15200,
  placeholderAudio: true,
  swapNote: '',
  lines: [
    StarterSampleLine(
      id: 's1',
      order: 1,
      startMs: 0,
      durationMs: 4800,
      text: 'I was wondering if you could give me a hand for a minute.',
      translations: {'zh-CN': '我想问问你能不能抽一分钟帮我个忙。'},
      reusableChunk: 'I was wondering if you could...',
      scenario: 'Polite request',
      scenarioTranslations: {'zh-CN': '礼貌求助'},
      tip: 'Link give me a',
      tipTranslations: {'zh-CN': '连读'},
    ),
    StarterSampleLine(
      id: 's2',
      order: 2,
      startMs: 5200,
      durationMs: 4600,
      text: "I'm running a bit behind, so let's keep it quick.",
      translations: {'zh-CN': '我有点赶时间，咱们简短一点说吧。'},
      reusableChunk: "I'm running a bit behind",
      scenario: 'Running late',
      scenarioTranslations: {'zh-CN': '时间紧'},
      tip: 'Stress behind',
      tipTranslations: {'zh-CN': '重读'},
    ),
    StarterSampleLine(
      id: 's3',
      order: 3,
      startMs: 10200,
      durationMs: 5000,
      text: "That makes total sense — I'll get back to you this afternoon.",
      translations: {'zh-CN': '完全明白了，我今天下午回复你。'},
      reusableChunk: "I'll get back to you",
      scenario: 'Follow-up',
      scenarioTranslations: {'zh-CN': '跟进'},
      tip: 'Pair with time',
      tipTranslations: {'zh-CN': '给时间'},
    ),
  ],
);

void main() {
  test(
    'composes 2 yesterday + 1 lowest struggle + 2 new without duplicates',
    () {
      final now = DateTime(2026, 12, 23, 10);
      final yesterday = DateTime(2026, 12, 22, 18);
      final older = DateTime(2026, 12, 18, 12);

      final plan = buildTodayFivePlan(
        now: now,
        craftEntries: [
          _craft(
            id: 'y1',
            text: 'Could we push it back an hour?',
            createdAt: yesterday,
            practiceCount: 2,
            bestScore: 90,
          ),
          _craft(
            id: 'y2',
            text: 'Let me double check that.',
            createdAt: yesterday.subtract(const Duration(hours: 1)),
            practiceCount: 1,
            bestScore: 88,
          ),
          _craft(
            id: 'y3',
            text: 'Extra yesterday line',
            createdAt: yesterday.subtract(const Duration(hours: 2)),
            practiceCount: 1,
          ),
          _craft(
            id: 'deleted',
            text: 'Should be ignored',
            createdAt: yesterday,
            deletedAt: now,
          ),
          _craft(
            id: 'c-low',
            text: 'Slightly rough craft line',
            createdAt: older,
            practiceCount: 1,
            bestScore: 76,
          ),
          _craft(
            id: 'fresh-1',
            text: 'Sounds like a plan.',
            createdAt: now.subtract(const Duration(hours: 1)),
            practiceCount: 0,
          ),
        ],
        recordings: [
          _recording(
            id: 'r-lowest',
            text: 'Recording that needs work',
            score: 62,
            createdAt: older,
          ),
        ],
        vocabularyContexts: [
          _context(id: 'v1', text: 'Sounds like a plan.', createdAt: now),
          _context(
            id: 'v2',
            text: 'I appreciate you stepping in.',
            createdAt: older,
          ),
        ],
        sampleManifest: _sample,
        localeTag: 'zh-CN',
      );

      expect(plan.items, hasLength(5));
      expect(plan.usedSampleFallback, isFalse);
      expect(plan.countForSlot(TodayFiveSlotKind.yesterday), 2);
      expect(plan.countForSlot(TodayFiveSlotKind.struggle), 1);
      expect(plan.countForSlot(TodayFiveSlotKind.fresh), 2);
      expect(
        plan.items.where((i) => i.slot == TodayFiveSlotKind.struggle).single.id,
        'recording:r-lowest',
      );
      expect(plan.items.map((i) => i.text).toSet(), hasLength(5));
      expect(plan.items.map((i) => i.id), contains('vocab:v2'));
    },
  );

  test('falls back to starter sample lines when history is empty', () {
    final plan = buildTodayFivePlan(
      now: DateTime(2026, 12, 23, 10),
      craftEntries: const [],
      recordings: const [],
      vocabularyContexts: const [],
      sampleManifest: _sample,
      localeTag: 'zh-CN',
    );

    expect(plan.usedSampleFallback, isTrue);
    expect(plan.items, hasLength(3));
    expect(
      plan.items.every((i) => i.slot == TodayFiveSlotKind.sampleFallback),
      isTrue,
    );
    expect(plan.items.first.isSample, isTrue);
    expect(plan.items.first.secondaryText, isNotEmpty);
  });
}
