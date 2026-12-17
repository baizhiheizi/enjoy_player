import 'dart:async';

import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/transcript/data/auto_translate_write_buffer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AutoTranslateWriteBuffer', () {
    test(
      'add overlays pending lines without mutating base and clears blank key',
      () {
        final buffer = AutoTranslateWriteBuffer(applyLines: (_, _) async {});
        const base = [
          TranscriptLine(text: '', startMs: 0, durationMs: 1000),
          TranscriptLine(
            text: 'Old',
            startMs: 1000,
            durationMs: 1000,
            sourceKey: 'k1',
          ),
        ];

        buffer.add(
          aiTranscriptId: 'ai-1',
          lineIndex: 0,
          text: '你好',
          sourceKey: 'k0',
        );
        buffer.add(
          aiTranscriptId: 'ai-1',
          lineIndex: 1,
          text: '   ',
          sourceKey: 'k1',
        );

        final overlaid = buffer.overlayPending('ai-1', base);
        expect(overlaid[0].text, '你好');
        expect(overlaid[0].sourceKey, 'k0');
        expect(overlaid[1].text, '   ');
        expect(overlaid[1].sourceKey, isNull);
        expect(base[0].text, '');

        buffer.dispose();
      },
    );

    test('clearTrack removes only the specified track', () async {
      final applied = <(String, Map<int, PendingAutoTranslateLine>)>[];
      final buffer = AutoTranslateWriteBuffer(
        applyLines: (id, updates) async => applied.add((id, updates)),
      );

      buffer.add(aiTranscriptId: 'ai-1', lineIndex: 0, text: 'A');
      buffer.add(aiTranscriptId: 'ai-2', lineIndex: 0, text: 'B');
      buffer.clearTrack('ai-1');

      await buffer.flush();
      expect(applied, hasLength(1));
      expect(applied.single.$1, 'ai-2');
      expect(applied.single.$2[0]?.text, 'B');

      buffer.dispose();
    });

    test(
      'flush serializes overlapping runs and drains trailing adds',
      () async {
        final firstEntered = Completer<void>();
        final firstGate = Completer<void>();
        final applied = <String>[];
        var callCount = 0;

        final buffer = AutoTranslateWriteBuffer(
          applyLines: (id, updates) async {
            callCount++;
            for (final entry in updates.entries) {
              applied.add('$id:${entry.key}:${entry.value.text}');
            }
            if (callCount == 1) {
              firstEntered.complete();
              await firstGate.future;
            }
          },
        );

        buffer.add(aiTranscriptId: 'ai-1', lineIndex: 0, text: 'First');
        final f1 = buffer.flush();
        await firstEntered.future;

        buffer.add(aiTranscriptId: 'ai-1', lineIndex: 1, text: 'Second');
        final f2 = buffer.flush();
        expect(applied, ['ai-1:0:First']);

        firstGate.complete();
        await Future.wait([f1, f2]);
        expect(applied, ['ai-1:0:First', 'ai-1:1:Second']);

        buffer.dispose();
      },
    );

    test(
      'dispose cancels pending debounce timer and ignores later adds',
      () async {
        var calls = 0;
        final buffer = AutoTranslateWriteBuffer(
          flushInterval: const Duration(milliseconds: 50),
          applyLines: (_, _) async {
            calls++;
          },
        );

        buffer.add(aiTranscriptId: 'ai-1', lineIndex: 0, text: 'Hello');
        buffer.clearTrack('ai-1');
        buffer.dispose();

        buffer.add(aiTranscriptId: 'ai-1', lineIndex: 0, text: 'Ignored');
        expect(buffer.isDisposed, isTrue);
        expect(buffer.hasPending, isFalse);

        await Future<void>.delayed(const Duration(milliseconds: 120));
        expect(calls, 0);
      },
    );

    test(
      'dispose swallows closed-DB errors from guarded final flush',
      () async {
        final errors = <Object>[];
        await runZonedGuarded(
          () async {
            final buffer = AutoTranslateWriteBuffer(
              flushInterval: const Duration(milliseconds: 50),
              applyLines: (_, _) async {
                throw StateError('Cannot do this on a closed database');
              },
            );

            buffer.add(aiTranscriptId: 'ai-1', lineIndex: 0, text: 'Pending');
            buffer.dispose();
            await Future<void>.delayed(const Duration(milliseconds: 120));
          },
          (error, _) {
            errors.add(error);
          },
        );

        expect(errors, isEmpty);
      },
    );
  });
}
