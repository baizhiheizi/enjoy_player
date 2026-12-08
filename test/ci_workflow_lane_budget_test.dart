import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _workflowPath = '.github/workflows/ci.yml';
const _fanoutScriptPath = '.github/scripts/run_ci_fanout.sh';
const _codegenLegPath = '.github/scripts/run_codegen_leg.sh';
const _mergeScriptPath = '.github/scripts/merge_shard_lcov.sh';
const _splitScriptPath = '.github/scripts/split_test_shards.sh';

const _hostLaneBudget = 12;

void main() {
  final workflow = File(_workflowPath).readAsStringSync();
  final fanout = File(_fanoutScriptPath).readAsStringSync();
  final runLines = fanout
      .split('\n')
      .where((line) => !line.trimLeft().startsWith('#'))
      .where((line) => line.contains('flutter test'))
      .toList();

  test('every flutter test leg carries an explicit lane cap', () {
    expect(runLines, isNotEmpty);
    for (final line in runLines) {
      expect(
        line,
        contains('--concurrency='),
        reason:
            '$line\nA leg without the cap falls back to cores/2 and '
            'oversubscribes the shared 24-core host beyond the 12-lane '
            'budget (ADR-0105).',
      );
      expect(
        line,
        isNot(contains('--total-shards')),
        reason:
            '$line\n--total-shards slices by case inside every file, so '
            'each shard still compiles the whole suite; shards must be '
            'explicit disjoint file lists.',
      );
    }
  });

  test('the workflow lane knobs stay inside the host budget', () {
    final shards = _envNumber(workflow, 'CI_TEST_SHARDS');
    final concurrency = _envNumber(workflow, 'CI_TEST_CONCURRENCY');
    expect(shards, greaterThan(0));
    expect(concurrency, greaterThan(0));
    expect(
      shards * concurrency,
      lessThanOrEqualTo(_hostLaneBudget),
      reason:
          'CI_TEST_SHARDS x CI_TEST_CONCURRENCY is the whole tester-process '
          'budget one CI run spends on the shared host. The budget belongs '
          'to the host, not to the job count, so fanning out inside one job '
          'does not raise it.',
    );
  });

  test('one job occupies the shared pool', () {
    final poolJobs = RegExp(
      r'runs-on: \[self-hosted, Linux, ci\]',
    ).allMatches(workflow).length;
    expect(
      poolJobs,
      1,
      reason:
          'every extra job on the shared pool costs a slot for its whole '
          'wall clock; the legs fan out inside the single ci job instead.',
    );
  });

  test('the legs fan out inside the one job', () {
    expect(File(_fanoutScriptPath).existsSync(), isTrue);
    expect(workflow, contains('run_ci_fanout.sh'));
    expect(fanout, contains('split_test_shards.sh'));
    expect(fanout, contains('--coverage-path='));
    expect(File(_splitScriptPath).existsSync(), isTrue);
  });

  test('the codegen leg never shares a build cache with the test legs', () {
    final leg = File(_codegenLegPath).readAsStringSync();
    expect(fanout, contains('run_codegen_leg.sh'));
    expect(
      leg,
      contains('worktree add'),
      reason:
          'check_codegen_drift.sh discards .dart_tool/build and kills the '
          'build daemons under it when build_runner stalls, and that path is '
          'the one every flutter test process runs its native-asset hook '
          'out of. The leg has to work on its own checkout.',
    );
    expect(leg, contains('worktree remove'));
    expect(leg, isNot(contains('check_codegen_drift.sh --fix')));
  });

  test('the fan-out kills its legs when the job goes away', () {
    expect(
      fanout,
      contains('trap cleanup EXIT'),
      reason:
          'cancel-in-progress and the job timeout can both end the job '
          'mid-fan-out; without a trap the legs keep holding lanes on a host '
          'shared with other projects',
    );
    expect(fanout, contains('kill -TERM -- "-\$pid"'));
    expect(
      fanout,
      contains('setsid'),
      reason:
          'killing a process group needs the leg to lead one, and a plain '
          'background job in a non-interactive shell does not',
    );
    expect(fanout, contains('pids=()'));
  });

  test('every CI script the job runs is reachable from the relevance gate', () {
    final pattern = RegExp(
      r"^\s*PATTERN:\s*'(.*)'\s*$",
      multiLine: true,
    ).firstMatch(workflow)!.group(1)!;
    final gate = RegExp(pattern);
    for (final script in [
      'run_ci_fanout.sh',
      'run_codegen_leg.sh',
      'check_codegen_drift.sh',
      'split_test_shards.sh',
      'merge_shard_lcov.sh',
      'check_coverage_gate.sh',
      'check_dart_format.sh',
      'test_git_hooks.sh',
      'check_no_new_path_deps.sh',
    ]) {
      expect(
        gate.hasMatch('.github/scripts/$script'),
        isTrue,
        reason:
            'a PR that edits only $script would compute relevant=false, skip '
            'every step and report both required checks green — the defect '
            '#1084 fixed for tool/prefetch_sqlite3_libs.sh. The paths-filter '
            'test only asserts paths ⊆ PATTERN, so it cannot catch this.',
      );
    }
  });

  test('a coverage failure reaches a required check', () {
    expect(
      workflow,
      contains('steps.verdict.outputs.coverage'),
      reason:
          'the aggregates read step outputs, not the verdict step\'s exit '
          'code, so a failed Coverage gate would red only the non-required CI '
          'check',
    );
    expect(workflow, contains('needs.ci.outputs.coverage'));
    expect(
      workflow,
      contains(
        "if: \${{ always() && steps.relevance.outputs.relevant == 'true' }}",
      ),
      reason:
          'without always() a failed Coverage gate fails the job and skips '
          'the verdict, leaving every output at pass',
    );
  });

  test('coverage instrumentation is a push-only cost', () {
    expect(
      workflow,
      contains("CI_TEST_COVERAGE: \${{ github.event_name != 'pull_request'"),
      reason:
          'instrumenting the shards costs 74% of the test wall clock, and '
          'the PR gate it buys is a 32% floor a 30-point regression clears',
    );
    expect(
      workflow,
      contains("github.event_name != 'pull_request' && steps.fanout.outcome"),
    );
    expect(fanout, contains('CI_TEST_COVERAGE'));
    expect(fanout, contains('--coverage --coverage-path='));
  });

  test('the coverage baseline is a ratchet, not a fixed floor', () {
    final codecov = File('codecov.yml').readAsStringSync();
    expect(
      codecov,
      contains('target: auto'),
      reason:
          'a fixed 32% target cannot tell a 30-point regression from a clean '
          'run; auto measures against the base commit instead',
    );
    expect(codecov, contains('threshold: 1%'));
  });

  test('the coverage baseline merges by union, not concatenation', () {
    expect(workflow, contains('merge_shard_lcov.sh'));
    expect(File(_mergeScriptPath).existsSync(), isTrue);
    expect(
      File(_mergeScriptPath).readAsStringSync(),
      contains('LH:%d'),
      reason:
          'the merge must recompute LH from the merged DA hits so the '
          'gate script sums true totals',
    );
  });

  test('the required aggregates keep their names and their verdicts', () {
    for (final entry in [
      ('  analyze-test:', 'Analyze & test', 'GATES', 'TESTS'),
      ('  codegen-drift:', 'Codegen drift', 'CODEGEN', 'CODEGEN'),
    ]) {
      final jobStart = workflow.indexOf(entry.$1);
      expect(
        jobStart,
        greaterThanOrEqualTo(0),
        reason: 'the zero-step aggregate keeps the required check name',
      );
      final block = workflow.substring(jobStart);
      expect(block, contains('name: ${entry.$2}'));
      expect(block, contains('needs: [ci]'));
      expect(block, contains('if: always()'));
      expect(block, contains(entry.$3));
      expect(block, contains(entry.$4));
      expect(block, contains('!= "pass"'));
      expect(block, contains('RELEVANT'));
    }
  });

  test(
    'merge_shard_lcov.sh unions records for a file two shards both cover',
    () async {
      if (Platform.isWindows) {
        return;
      }
      final dir = await Directory.systemTemp.createTemp('lcov_merge_test_');
      addTearDown(() => dir.delete(recursive: true));
      File('${dir.path}/a.info').writeAsStringSync('''
SF:lib/a.dart
DA:1,1
DA:2,0
DA:3,1
LF:3
LH:2
end_of_record
SF:lib/shared.dart
DA:10,1
DA:11,0
LF:20
LH:1
end_of_record
''');
      File('${dir.path}/b.info').writeAsStringSync('''
SF:lib/shared.dart
DA:10,1
DA:11,1
DA:12,0
LF:20
LH:2
end_of_record
SF:lib/b.dart
DA:5,1
LF:5
LH:1
end_of_record
''');

      final result = await Process.run('bash', [
        _mergeScriptPath,
        '${dir.path}/merged.info',
        '${dir.path}/a.info',
        '${dir.path}/b.info',
      ]);
      expect(result.exitCode, 0, reason: result.stderr.toString());

      final merged = File('${dir.path}/merged.info').readAsStringSync();
      expect('SF:lib/shared.dart'.allMatches(merged), hasLength(1));
      expect('SF:lib/a.dart'.allMatches(merged), hasLength(1));
      expect('SF:lib/b.dart'.allMatches(merged), hasLength(1));
      expect('DA:10,1'.allMatches(merged), hasLength(1));
      expect(merged, contains('DA:11,1'));
      expect(merged, contains('DA:12,0'));
      expect(merged, contains('LF:20'));

      var lf = 0;
      var lh = 0;
      for (final line in merged.split('\n')) {
        if (line.startsWith('LF:')) lf += int.parse(line.substring(3));
        if (line.startsWith('LH:')) lh += int.parse(line.substring(3));
      }
      expect(lf, 28);
      expect(lh, 5);
    },
    timeout: const Timeout(Duration(seconds: 60)),
  );
}

int _envNumber(String workflow, String name) {
  final match = RegExp("$name: '(\\d+)'").firstMatch(workflow);
  expect(
    match,
    isNotNull,
    reason: '$name must be declared in the workflow env',
  );
  return int.parse(match!.group(1)!);
}
