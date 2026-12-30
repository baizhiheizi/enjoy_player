@Tags(['perf'])
library;

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/player/application/word_practice_session.dart';

const int _kWarmupPasses = 200;
const int _kSamples = 30;
const int _kRounds = 3;
const int _kTicksPerPass = 2000;

int _benchSink = 0;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('position tick provider read A/B (local only)', () async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    final sessionProvider = wordPracticeSessionProvider('m1');
    container.read(sessionProvider.notifier).state = const WordPracticeState(
      loopStartMs: 0,
      loopEndMs: 2400,
    );

    final mode = Platform.environment['POSITION_TICK_BENCH_MODE'] ?? 'hoisted';
    final provider = wordPracticeSessionProvider('m1');

    final pass = mode == 'legacy'
        ? () {
            var sink = 0;
            for (var i = 0; i < _kTicksPerPass; i++) {
              final wordLoopActive =
                  container.read(wordPracticeSessionProvider('m1').exists) &&
                  container.read(wordPracticeSessionProvider('m1')).isLooping;
              sink += wordLoopActive ? 1 : 0;
            }
            _benchSink = sink;
          }
        : () {
            var sink = 0;
            for (var i = 0; i < _kTicksPerPass; i++) {
              final wordLoopActive =
                  container.read(provider.exists) &&
                  container.read(provider).isLooping;
              sink += wordLoopActive ? 1 : 0;
            }
            _benchSink = sink;
          };

    final medians = <double>[];
    for (var round = 0; round < _kRounds; round++) {
      for (var i = 0; i < _kWarmupPasses; i++) {
        pass();
      }
      final samples = <double>[];
      for (var i = 0; i < _kSamples; i++) {
        final sw = Stopwatch()..start();
        pass();
        sw.stop();
        samples.add(sw.elapsedMicroseconds / 1000);
      }
      samples.sort();
      medians.add(samples[samples.length ~/ 2]);
    }

    // ignore: avoid_print
    print(
      'position tick provider read bench ($mode): '
      '${medians.map((m) => m.toStringAsFixed(3)).join("/")} ms/pass '
      'sink=$_benchSink',
    );
    expect(_benchSink, _kTicksPerPass);
    expect(medians, isNotEmpty);
  }, skip: 'Local-only microbenchmark; run with --run-skipped.');
}
