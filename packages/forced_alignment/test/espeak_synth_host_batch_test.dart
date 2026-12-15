import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:forced_alignment/forced_alignment.dart';
import 'package:forced_alignment/src/synth/espeak_synth_host.dart';
import 'package:forced_alignment/src/synth/native_paths.dart';

void main() {
  setUp(() {
    debugResetEspeakPathCache();
    EspeakSynthHost.debugResetReceivePortCount();
    EspeakSynthHost.debugResetBatchHooks();
  });

  tearDown(() {
    EspeakSynthHost.debugResetBatchHooks();
  });

  test('synthesizeBatch uses 1 path resolution and 1 ReceivePort', () async {
    final texts = ['hello world', 'good morning', 'forced alignment'];
    final batch = await EspeakSynthHost.synthesizeBatch(
      texts: texts,
      language: 'en-US',
    );
    expect(batch, hasLength(3));
    for (final item in batch) {
      expect(item, isA<ReferenceAudio>());
      final ref = item as ReferenceAudio;
      expect(ref.pcm, isNotEmpty);
      expect(ref.words, isNotEmpty);
    }
    expect(debugEspeakLibraryResolveCount, 1);
    expect(debugEspeakDataResolveCount, 1);
    expect(EspeakSynthHost.debugReceivePortCount, 1);
  });

  test('phonemizeLines uses 1 path resolution and 1 ReceivePort', () async {
    final outcome = await phonemizeLines(
      texts: const ['hello world', '', 'good morning', 'test sentence'],
      language: 'en-US',
    );
    expect(outcome, isA<PhonemizeSuccess>());
    final lines = (outcome as PhonemizeSuccess).lines;
    expect(lines, hasLength(4));
    expect(lines[0].words, isNotEmpty);
    expect(lines[1].words, isEmpty);
    expect(lines[2].words, isNotEmpty);
    expect(lines[3].words, isNotEmpty);
    expect(debugEspeakLibraryResolveCount, 1);
    expect(debugEspeakDataResolveCount, 1);
    expect(EspeakSynthHost.debugReceivePortCount, 1);
  });

  test('alignSegments batches eSpeak synthesis in 1 ReceivePort', () async {
    final synthPcm = await EspeakSynthHost.synthesize(
      text: 'hello world good morning',
      language: 'en-US',
    );
    debugResetEspeakPathCache();
    EspeakSynthHost.debugResetReceivePortCount();

    final padded = Float32List(6 * kAlignmentSampleRate);
    padded.setRange(
      0,
      synthPcm.pcm.length < padded.length ? synthPcm.pcm.length : padded.length,
      synthPcm.pcm,
    );
    final outcome = await alignSegments(
      sourcePcm16k: padded,
      language: 'en-US',
      segments: const [
        AlignmentSegment(text: 'hello world', startTime: 0, endTime: 2, id: 0),
        AlignmentSegment(text: 'good morning', startTime: 2, endTime: 4, id: 1),
      ],
    );
    expect(outcome, isA<AlignmentSuccess>());
    expect(debugEspeakLibraryResolveCount, 1);
    expect(debugEspeakDataResolveCount, 1);
    expect(EspeakSynthHost.debugReceivePortCount, 1);
  });

  test('synthesizeBatch respects pre-cancelled token', () async {
    final cancel = AlignmentCancelToken()..cancel();
    await expectLater(
      EspeakSynthHost.synthesizeBatch(
        texts: const ['hello', 'world'],
        language: 'en-US',
        cancel: cancel,
      ),
      throwsA(
        isA<SpokenReferenceException>().having(
          (e) => e.reason,
          'reason',
          AlignmentFailureReason.cancelled,
        ),
      ),
    );
    expect(EspeakSynthHost.debugReceivePortCount, 0);
  });

  test('synthesizeBatch supports cooperative in-flight cancel', () async {
    final cancel = AlignmentCancelToken();
    final texts = List<String>.filled(40, 'hello world good morning');
    final future = EspeakSynthHost.synthesizeBatch(
      texts: texts,
      language: 'en-US',
      cancel: cancel,
    );
    cancel.cancel();
    await expectLater(
      future,
      throwsA(
        isA<SpokenReferenceException>().having(
          (e) => e.reason,
          'reason',
          AlignmentFailureReason.cancelled,
        ),
      ),
    );
  });

  test(
    'synthesizeBatch stops synthesizing items after mid-batch cancel',
    () async {
      final cancel = AlignmentCancelToken();
      const total = 40;
      EspeakSynthHost.debugOnBatchItemSynthesized = (count) {
        if (count >= 1) cancel.cancel();
      };
      final future = EspeakSynthHost.synthesizeBatch(
        texts: List<String>.filled(total, 'hello world good morning'),
        language: 'en-US',
        cancel: cancel,
      );
      await expectLater(
        future,
        throwsA(
          isA<SpokenReferenceException>().having(
            (e) => e.reason,
            'reason',
            AlignmentFailureReason.cancelled,
          ),
        ),
      );
      expect(EspeakSynthHost.debugLastBatchSynthesizedCount, greaterThan(0));
      expect(EspeakSynthHost.debugLastBatchSynthesizedCount, lessThan(total));
    },
  );
}
