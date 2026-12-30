import 'dart:ffi';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forced_alignment/forced_alignment.dart';
import 'package:forced_alignment/src/alignment_isolate.dart';
import 'package:forced_alignment/src/synth/espeak_events.dart';
import 'package:forced_alignment/src/synth/espeak_ng_bindings.dart';
import 'package:forced_alignment/src/synth/espeak_ng_synthesizer.dart';
import 'package:forced_alignment/src/synth/espeak_synth_host.dart';

import 'helpers/fake_spoken_synthesizer.dart';

@pragma('vm:entry-point')
void _exitingEspeakWorker(SendPort ready) {
  final inbox = ReceivePort();
  inbox.listen((_) {
    Isolate.exit();
  });
  ready.send(inbox.sendPort);
}

@pragma('vm:entry-point')
void _crashingEspeakWorker(SendPort ready) {
  final inbox = ReceivePort();
  inbox.listen((_) {
    throw StateError('simulated native crash');
  });
  ready.send(inbox.sendPort);
}

@pragma('vm:entry-point')
void _hangingEspeakWorker(SendPort ready) {
  final inbox = ReceivePort();
  inbox.listen((_) {});
  ready.send(inbox.sendPort);
}

@pragma('vm:entry-point')
void _exitingAlignWorker(SendPort ready) {
  final inbox = ReceivePort();
  inbox.listen((_) {
    Isolate.exit();
  });
  ready.send(inbox.sendPort);
}

void main() {
  tearDown(() {
    EspeakSynthHost.debugKillHost();
    EspeakSynthHost.debugResetBatchHooks();
    debugResetAlignWorkerStats();
    debugKillAlignWorkerForTest();
  });

  test('collectEspeakEvents reads past the former 64-event cap', () {
    const count = 95;
    final ptr = calloc<EspeakEvent>(count + 1);
    try {
      for (var i = 0; i < count; i++) {
        ptr[i].type = i.isEven ? espeakEventWord : espeakEventPhoneme;
        ptr[i].textPosition = i + 1;
        ptr[i].length = 3;
        ptr[i].audioPosition = i * 10;
        if (i.isOdd) {
          ptr[i].idBytes[0] = 0x61;
          ptr[i].idBytes[1] = 0;
        }
      }
      ptr[count].type = espeakEventListTerminated;

      final words = <EspeakWordEvent>[];
      final phones = <EspeakPhoneEvent>[];
      collectEspeakEvents(ptr, words, phones);

      expect(words.length + phones.length, count);
      expect(words, hasLength(48));
      expect(phones, hasLength(47));
      expect(words.last.textPosition, count);
    } finally {
      calloc.free(ptr);
    }
  });

  test(
    'EspeakSynthHost fails fast on unexpected isolate exit and recovers',
    () async {
      EspeakSynthHost.debugIsolateEntryOverride = _exitingEspeakWorker;

      await expectLater(
        EspeakSynthHost.synthesizeBatch(
          texts: const ['hello'],
          language: 'en-US',
          itemTimeout: const Duration(seconds: 5),
        ).timeout(const Duration(seconds: 2)),
        throwsA(
          isA<SpokenReferenceException>().having(
            (e) => e.message,
            'message',
            contains('exited'),
          ),
        ),
      );

      EspeakSynthHost.debugIsolateEntryOverride = null;
      final recovered = await EspeakSynthHost.synthesizeBatch(
        texts: const ['hello'],
        language: 'en-US',
      );
      expect(recovered, hasLength(1));
      expect(recovered.single, isA<ReferenceAudio>());
    },
  );

  test('EspeakSynthHost fails fast on uncaught isolate error', () async {
    EspeakSynthHost.debugIsolateEntryOverride = _crashingEspeakWorker;

    await expectLater(
      EspeakSynthHost.synthesizeBatch(
        texts: const ['hello'],
        language: 'en-US',
        itemTimeout: const Duration(seconds: 5),
      ).timeout(const Duration(seconds: 2)),
      throwsA(
        isA<SpokenReferenceException>().having(
          (e) => e.message,
          'message',
          contains('crashed'),
        ),
      ),
    );
  });

  test('EspeakSynthHost watchdog times out when no progress arrives', () async {
    EspeakSynthHost.debugIsolateEntryOverride = _hangingEspeakWorker;

    await expectLater(
      EspeakSynthHost.synthesizeBatch(
        texts: const ['hello'],
        language: 'en-US',
        itemTimeout: const Duration(milliseconds: 50),
      ).timeout(const Duration(seconds: 2)),
      throwsA(
        isA<SpokenReferenceException>().having(
          (e) => e.reason,
          'reason',
          AlignmentFailureReason.timedOut,
        ),
      ),
    );
  });

  test('align worker fails fast on abrupt exit and respawns cleanly', () async {
    const synth = FakeSpokenSynthesizer(durationSeconds: 2);
    final pcm = synth.synthesize(text: 'hello world', language: 'en-US').pcm;

    debugSetAlignWorkerEntryOverride(_exitingAlignWorker);
    final failed = await align(
      sourcePcm16k: pcm,
      transcript: 'hello world',
      language: 'en-US',
      timeout: const Duration(seconds: 5),
      synthesizer: synth,
    ).timeout(const Duration(seconds: 2));

    expect(failed, isA<AlignmentFailed>());
    expect(
      (failed as AlignmentFailed).failure.reason,
      AlignmentFailureReason.internal,
    );

    debugSetAlignWorkerEntryOverride(null);
    final recovered = await align(
      sourcePcm16k: pcm,
      transcript: 'hello world',
      language: 'en-US',
      synthesizer: synth,
    );
    expect(recovered, isA<AlignmentSuccess>());
  });

  test(
    'alignSegments uses per-item watchdog instead of multiplying by cue count',
    () async {
      const synth = FakeSpokenSynthesizer(durationSeconds: 2);
      final pcm = Float32List(2 * kAlignmentSampleRate);

      debugSetAlignWorkerEntryOverride(_hangingEspeakWorker);
      final sw = Stopwatch()..start();
      final outcome = await alignSegments(
        sourcePcm16k: pcm,
        language: 'en-US',
        timeout: const Duration(milliseconds: 60),
        segments: [
          for (var i = 0; i < 20; i++)
            AlignmentSegment(text: 'hello', startTime: 0, endTime: 2, id: i),
        ],
        synthesizer: synth,
      ).timeout(const Duration(seconds: 2));
      sw.stop();

      expect(
        (outcome as AlignmentFailed).failure.reason,
        AlignmentFailureReason.timedOut,
      );
      expect(sw.elapsedMilliseconds, lessThan(800));
    },
  );
}
