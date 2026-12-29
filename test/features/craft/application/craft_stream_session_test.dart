import 'dart:async';
import 'dart:io';

import 'package:enjoy_player/data/api/services/ai/craft_ai_api.dart';
import 'package:enjoy_player/features/craft/application/craft_stream_session.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';

CraftEntryModel _accumulator() => pendingCraftStreamEntry(
  inputKind: CraftInputKind.voice,
  sourceText: '...',
  targetLanguage: 'en-US',
  id: 'pending-fixed',
);

void main() {
  group('pendingCraftStreamEntry', () {
    test('is a streaming native-or-mixed placeholder with empty texts', () {
      final entry = pendingCraftStreamEntry(
        inputKind: CraftInputKind.text,
        sourceText: '排期太紧',
        targetLanguage: 'en-US',
        id: 'pending-1',
      );
      expect(entry.id, 'pending-1');
      expect(entry.inputKind, CraftInputKind.text);
      expect(entry.inputMode, CraftInputMode.nativeOrMixed);
      expect(entry.sourceText, '排期太紧');
      expect(entry.naturalText, isEmpty);
      expect(entry.isStreaming, isTrue);
    });

    test('generates a pending- prefixed id when none is given', () {
      final entry = pendingCraftStreamEntry(
        inputKind: CraftInputKind.text,
        sourceText: 'x',
        targetLanguage: 'en-US',
      );
      expect(entry.id, startsWith('pending-'));
    });
  });

  group('reduceCraftStreamStep', () {
    test('entry_created swaps in the server id and timestamps', () {
      final current = _accumulator();
      final created = DateTime.utc(2026, 12, 7, 9);
      final step = reduceCraftStreamStep(
        current,
        CraftEntryCreatedEvent(id: 'entry-1', createdAt: created),
      );
      expect(step.status, isNull);
      expect(step.entry.id, 'entry-1');
      expect(step.entry.createdAt, created);
      expect(step.entry.updatedAt, created);
      expect(step.entry.inputKind, CraftInputKind.voice);
      expect(step.entry.sourceText, '...');
      expect(step.entry.targetLanguage, 'en-US');
      expect(step.entry.isStreaming, isTrue);
    });

    test('source updates text, language, and mode and publishes rewriting', () {
      final current = _accumulator();
      const event = CraftSourceEvent(
        sourceText: '排期太紧',
        detectedLanguage: 'zh',
        inputMode: CraftInputMode.nativeOrMixed,
      );
      final step = reduceCraftStreamStep(current, event);
      expect(step.status, kCraftStreamStatusRewriting);
      expect(step.entry.sourceText, '排期太紧');
      expect(step.entry.sourceLanguage, 'zh');
      expect(step.entry.inputMode, CraftInputMode.nativeOrMixed);
    });

    test('rewrite_done fills the texts and publishes synthesizing', () {
      final current = reduceCraftStreamStep(
        _accumulator(),
        CraftEntryCreatedEvent(id: 'entry-1', createdAt: DateTime.utc(2026)),
      ).entry;
      const event = CraftRewriteDoneEvent(
        inputMode: CraftInputMode.l2Polish,
        naturalText: 'The timeline is too tight.',
        conciseText: 'Too tight.',
        formalText: 'Our timeline is constrained.',
        highlights: [CraftHighlight(phrase: 'too tight', note: '时间太紧')],
        tip: 'Use tight for deadlines.',
      );
      final step = reduceCraftStreamStep(current, event);
      expect(step.status, kCraftStreamStatusSynthesizing);
      expect(step.entry.naturalText, 'The timeline is too tight.');
      expect(step.entry.conciseText, 'Too tight.');
      expect(step.entry.formalText, 'Our timeline is constrained.');
      expect(step.entry.inputMode, CraftInputMode.l2Polish);
      expect(step.entry.highlights.single.phrase, 'too tight');
      expect(step.entry.tip, 'Use tight for deadlines.');
    });

    test('audio_ready appends the variant under its key without a status', () {
      final current = reduceCraftStreamStep(
        _accumulator(),
        CraftEntryCreatedEvent(id: 'entry-1', createdAt: DateTime.utc(2026)),
      ).entry;
      const event = CraftAudioReadyEvent(
        variant: CraftVariant.natural,
        voice: 'en-US-AvaMultilingualNeural',
        speed: 1.0,
        audioUrl: 'https://enjoy.test/audio/natural.mp3',
        durationMs: 1100,
      );
      final step = reduceCraftStreamStep(current, event);
      expect(step.status, isNull);
      expect(step.entry.voice, 'en-US-AvaMultilingualNeural');
      expect(
        step.entry.audioVariants['natural:en-US-AvaMultilingualNeural:100'],
        isA<CraftAudioVariantMeta>(),
      );
    });

    test(
      'slow-speed audio lands under the 85 key and keeps earlier variants',
      () {
        final current = reduceCraftStreamStep(
          _accumulator(),
          const CraftAudioReadyEvent(
            variant: CraftVariant.natural,
            voice: 'v1',
            speed: 1.0,
            audioUrl: 'a.mp3',
          ),
        ).entry;
        final step = reduceCraftStreamStep(
          current,
          const CraftAudioReadyEvent(
            variant: CraftVariant.natural,
            voice: 'v1',
            speed: 0.85,
            audioUrl: 'slow.mp3',
          ),
        );
        expect(
          step.entry.audioVariants.keys,
          containsAll(['natural:v1:100', 'natural:v1:85']),
        );
      },
    );

    test('terminal events leave the accumulator unchanged', () {
      final current = _accumulator();
      final done = CraftDoneEvent(
        entry: CraftEntryModel(
          id: 'entry-1',
          inputKind: CraftInputKind.text,
          inputMode: CraftInputMode.nativeOrMixed,
          sourceText: 'x',
          targetLanguage: 'en-US',
          naturalText: 'n',
          conciseText: 'c',
          formalText: 'f',
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
        creditsCharged: 10,
      );
      expect(reduceCraftStreamStep(current, done).entry, same(current));
      expect(reduceCraftStreamStep(current, done).status, isNull);
      const error = CraftErrorEvent(error: 'x', message: 'm', statusCode: 500);
      expect(reduceCraftStreamStep(current, error).entry, same(current));
    });
  });

  group('CraftStreamSession', () {
    test('reduces a full happy path and returns the done entry', () async {
      final now = DateTime.utc(2026, 12, 7, 9);
      final controller = StreamController<CraftStreamEvent>();
      addTearDown(() => controller.close());
      final steps = <CraftStreamStep>[];
      final failures = <CraftFailure>[];
      final session = CraftStreamSession(
        inputKind: CraftInputKind.text,
        initialEntry: _accumulator(),
        streamFactory: () => controller.stream,
        onStep: steps.add,
        onFailure: failures.add,
      );

      final done = session.run();
      controller.add(CraftEntryCreatedEvent(id: 'entry-1', createdAt: now));
      controller.add(
        const CraftSourceEvent(
          sourceText: '排期太紧',
          inputMode: CraftInputMode.nativeOrMixed,
        ),
      );
      controller.add(
        const CraftRewriteDoneEvent(
          inputMode: CraftInputMode.nativeOrMixed,
          naturalText: 'The timeline is too tight.',
          conciseText: 'Too tight.',
          formalText: 'Our timeline is constrained.',
          highlights: [],
        ),
      );
      controller.add(
        CraftDoneEvent(
          entry: reduceCraftStreamStep(
            reduceCraftStreamStep(
              reduceCraftStreamStep(
                _accumulator(),
                CraftEntryCreatedEvent(id: 'entry-1', createdAt: now),
              ).entry,
              const CraftSourceEvent(
                sourceText: '排期太紧',
                inputMode: CraftInputMode.nativeOrMixed,
              ),
            ).entry,
            const CraftRewriteDoneEvent(
              inputMode: CraftInputMode.nativeOrMixed,
              naturalText: 'The timeline is too tight.',
              conciseText: 'Too tight.',
              formalText: 'Our timeline is constrained.',
              highlights: [],
            ),
          ).entry,
          creditsCharged: 168,
        ),
      );
      await controller.close();

      final outcome = await done;
      expect(failures, isEmpty);
      expect(steps, hasLength(3));
      expect(steps[0].status, isNull);
      expect(steps[1].status, kCraftStreamStatusRewriting);
      expect(steps[2].status, kCraftStreamStatusSynthesizing);
      expect(outcome, isA<CraftStreamDone>());
      final entry = (outcome as CraftStreamDone).entry;
      expect(entry.id, 'entry-1');
      expect(entry.isStreaming, isFalse);
    });

    test(
      'an error event publishes the mapped failure and ends incomplete',
      () async {
        final controller = StreamController<CraftStreamEvent>();
        addTearDown(() => controller.close());
        final failures = <CraftFailure>[];
        final session = CraftStreamSession(
          inputKind: CraftInputKind.text,
          initialEntry: _accumulator(),
          streamFactory: () => controller.stream,
          onStep: (_) {},
          onFailure: failures.add,
        );

        final done = session.run();
        controller.add(
          const CraftErrorEvent(
            error: 'insufficient_credits',
            message: 'not enough credits',
            statusCode: 402,
          ),
        );
        await controller.close();

        final outcome = await done;
        expect(failures.single, isA<CraftCreditsFailure>());
        expect(outcome, isA<CraftStreamIncomplete>());
      },
    );

    test(
      'a transport error maps through the voice-aware failure mapper',
      () async {
        final controller = StreamController<CraftStreamEvent>();
        addTearDown(() => controller.close());
        final failures = <CraftFailure>[];
        final session = CraftStreamSession(
          inputKind: CraftInputKind.voice,
          initialEntry: _accumulator(),
          streamFactory: () => controller.stream,
          onStep: (_) {},
          onFailure: failures.add,
        );

        final done = session.run();
        controller.addError(const SocketException('dropped'));
        await controller.close();

        final outcome = await done;
        expect(failures.single, isA<CraftOfflineFailure>());
        expect(outcome, isA<CraftStreamIncomplete>());
      },
    );

    test('cancel() releases a waiting run as incomplete', () async {
      final controller = StreamController<CraftStreamEvent>();
      addTearDown(() => controller.close());
      final session = CraftStreamSession(
        inputKind: CraftInputKind.text,
        initialEntry: _accumulator(),
        streamFactory: () => controller.stream,
        onStep: (_) {},
        onFailure: (_) {},
      );

      final done = session.run();
      await session.cancel();

      expect(await done, isA<CraftStreamIncomplete>());
    });

    test(
      'long_text_handoff finishes with CraftStreamLongTextHandoff',
      () async {
        final controller = StreamController<CraftStreamEvent>();
        addTearDown(() => controller.close());
        final failures = <CraftFailure>[];
        final session = CraftStreamSession(
          inputKind: CraftInputKind.voice,
          initialEntry: _accumulator(),
          streamFactory: () => controller.stream,
          onStep: (_) {},
          onFailure: failures.add,
        );

        final done = session.run();
        controller.add(
          const CraftLongTextHandoffEvent(
            sourceText: 'Long spoken draft.',
            detectedLanguage: 'en',
            inputMode: CraftInputMode.nativeOrMixed,
            durationMs: 42000,
          ),
        );
        final outcome = await done;
        expect(failures, isEmpty);
        expect(outcome, isA<CraftStreamLongTextHandoff>());
        final handoff = (outcome as CraftStreamLongTextHandoff).event;
        expect(handoff.sourceText, 'Long spoken draft.');
        expect(handoff.durationMs, 42000);
      },
    );

    test(
      'error event logging never writes raw SSE strings or newlines to logs',
      () async {
        final controller = StreamController<CraftStreamEvent>();
        addTearDown(() => controller.close());
        final testLogger = Logger.detached('craft.stream.test')
          ..level = Level.ALL;
        final logged = <String>[];
        final sub = testLogger.onRecord.listen(
          (rec) => logged.add(rec.message),
        );
        addTearDown(sub.cancel);

        final session = CraftStreamSession(
          inputKind: CraftInputKind.voice,
          initialEntry: _accumulator(),
          streamFactory: () => controller.stream,
          onStep: (_) {},
          onFailure: (_) {},
          log: testLogger,
        );

        final done = session.run();
        controller.add(
          const CraftErrorEvent(
            error: 'forged_err\n[SEVERE] fake entry',
            message: 'secret payload\r\nFAKE LINE',
            statusCode: 422,
          ),
        );
        await controller.close();
        await done;

        expect(logged, hasLength(1));
        expect(logged.single, contains('status=422'));
        expect(logged.single, contains('CraftEmptyTranscriptFailure'));
        expect(logged.single, isNot(contains('forged_err')));
        expect(logged.single, isNot(contains('secret payload')));
        expect(logged.single, isNot(contains('\n')));
        expect(logged.single, isNot(contains('\r')));
      },
    );

    test(
      'error event maps HTTP 403 pro_required error field to CraftProRequiredFailure',
      () async {
        final controller = StreamController<CraftStreamEvent>();
        addTearDown(() => controller.close());
        final failures = <CraftFailure>[];
        final session = CraftStreamSession(
          inputKind: CraftInputKind.text,
          initialEntry: _accumulator(),
          streamFactory: () => controller.stream,
          onStep: (_) {},
          onFailure: failures.add,
        );

        final done = session.run();
        controller.add(
          const CraftErrorEvent(
            error: 'pro_required',
            message: 'Upgrade to Pro',
            statusCode: 403,
          ),
        );
        await controller.close();
        await done;

        expect(failures, hasLength(1));
        expect(failures.single, isA<CraftProRequiredFailure>());
      },
    );
  });
}
