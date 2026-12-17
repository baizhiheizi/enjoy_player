import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/shadow_reading/application/echo_practice_session.dart';
import 'package:enjoy_player/features/shadow_reading/application/shadow_take_providers.dart';
import 'package:flutter_test/flutter_test.dart';

RecordingRow _row({
  required String id,
  required int startedAtMs,
  String language = 'en',
  String targetType = 'media',
  String targetId = 't1',
  String referenceText = '',
  int duration = 1500,
}) {
  final ts = DateTime.fromMillisecondsSinceEpoch(startedAtMs);
  return RecordingRow(
    id: id,
    targetType: targetType,
    targetId: targetId,
    referenceStart: 0,
    referenceDuration: 1500,
    referenceText: referenceText,
    language: language,
    duration: duration,
    createdAt: ts,
    updatedAt: ts,
  );
}

void main() {
  group('shortEchoSaveError', () {
    test('returns trimmed string unchanged when short enough', () {
      expect(shortEchoSaveError('boom'), 'boom');
    });

    test('collapses internal whitespace to single spaces', () {
      expect(shortEchoSaveError('line1\nline2\tline3'), 'line1 line2 line3');
    });

    test('trims leading and trailing whitespace', () {
      expect(shortEchoSaveError('   hi   '), 'hi');
    });

    test('passes through 180-char strings verbatim', () {
      final s = 'x' * 180;
      expect(shortEchoSaveError(s), s);
      expect(shortEchoSaveError(s).length, 180);
    });

    test('truncates long strings to 177 chars + ellipsis', () {
      final s = 'x' * 500;
      final out = shortEchoSaveError(s);
      expect(out.length, 178);
      expect(out, endsWith('…'));
    });

    test('handles Exception objects via toString()', () {
      final out = shortEchoSaveError(Exception('disk full'));
      expect(out, contains('disk full'));
    });

    test('handles empty error strings', () {
      expect(shortEchoSaveError(''), '');
    });

    test('handles multi-line stack-like strings', () {
      const raw = 'Error: bad\n  at foo()\n  at bar()';
      final out = shortEchoSaveError(raw);
      expect(out, contains('Error: bad'));
      expect(out.contains('\n'), isFalse);
    });
  });

  group('resolveSelectedTake', () {
    final rows = [
      _row(id: 'a', startedAtMs: 1000),
      _row(id: 'b', startedAtMs: 2000),
      _row(id: 'c', startedAtMs: 3000),
    ];

    test('returns null when the list is empty', () {
      expect(resolveSelectedTake(const [], 'a'), isNull);
    });

    test('returns null when the list is empty even with a selectedId', () {
      expect(resolveSelectedTake(const [], null), isNull);
    });

    test('returns the matching row when selectedId is present', () {
      expect(resolveSelectedTake(rows, 'b')?.id, 'b');
      expect(resolveSelectedTake(rows, 'a')?.id, 'a');
    });

    test('returns the first row when selectedId is null', () {
      expect(resolveSelectedTake(rows, null)?.id, 'a');
    });

    test('returns the first row when selectedId does not match', () {
      expect(resolveSelectedTake(rows, 'missing')?.id, 'a');
    });

    test('returns the first row when selectedId is empty', () {
      expect(resolveSelectedTake(rows, '')?.id, 'a');
    });
  });
}
