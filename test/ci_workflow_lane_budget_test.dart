import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _workflowPath = '.github/workflows/ci.yml';
const _fanoutScriptPath = '.github/scripts/run_ci_fanout.sh';
const _codegenLegPath = '.github/scripts/run_codegen_leg.sh';
const _codegenDriftPath = '.github/scripts/check_codegen_drift.sh';
const _pubGetPath = '.github/scripts/pub_get.sh';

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
            'each shard still compiles the whole suite.',
      );
    }
  });

  test('the lane knob stays inside the host budget', () {
    final lanes = _envNumber(workflow, 'CI_TEST_LANES');
    expect(lanes, greaterThan(0));
    expect(
      lanes,
      lessThanOrEqualTo(_hostLaneBudget),
      reason:
          'CI_TEST_LANES is the whole tester-process budget one CI run '
          'spends on the shared host. The budget belongs to the host, not to '
          'the job count, so one job at 12 lanes is the same load as four '
          'jobs at three.',
    );
  });

  test('one job occupies the shared pool', () {
    final poolJobs = RegExp(r'runs-on: \[self-hosted, Linux, ci\]')
        .allMatches(workflow)
        .length;
    expect(
      poolJobs,
      1,
      reason:
          'every extra job on the shared pool costs a slot for its whole '
          'wall clock; the legs run inside the single ci job instead.',
    );
  });

  test('the relevance gate stays off the shared pool', () {
    expect(
      workflow,
      contains('name: Detect relevant changes'),
      reason:
          'ci carries the ci-approval environment, so a docs-only PR from an '
          'outside contributor would sit in Waiting for a reviewer with '
          'nothing to approve. The gate has to decide before that job starts.',
    );
    final changesBlock = workflow.substring(
      workflow.indexOf('  changes:'),
      workflow.indexOf('  ci:'),
    );
    expect(changesBlock, contains('runs-on: ubuntu-slim'));
    expect(workflow, contains('needs: [changes]'));
  });

  test('the legs never share a workspace build directory', () {
    expect(File(_fanoutScriptPath).existsSync(), isTrue);
    expect(workflow, contains('run_ci_fanout.sh'));
    expect(
      fanout,
      contains('wait_wave'),
      reason:
          'two root-package flutter test processes writing '
          'build/unit_test_assets can disagree about the shader backend — '
          'run 48014315094 lost 62 tests to "Found stages: Vulkan" that way. '
          'Exactly one runs at a time, so the second wave waits.',
    );
    expect(
      fanout,
      isNot(contains('split_test_shards')),
      reason:
          'one process over the whole suite compiles it once and needs no '
          'file partition; the shards only existed to give four jobs '
          'something to run.',
    );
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

  test('every leg is bounded independently of the job timeout', () {
    expect(
      fanout,
      contains('timeout --kill-after=30'),
      reason:
          '--timeout=5m bounds a test, not the flutter test process: a leg '
          'stuck in pub get or a blocked isolate would otherwise run to the '
          'job timeout and take every other leg down with it',
    );
    expect(workflow, contains("CI_LEG_TIMEOUT: '100m'"));
    expect(workflow, contains('timeout-minutes: 120'));
  });

  test('the leg total is captured before the pid list is cleared', () {
    expect(
      fanout,
      contains('total_legs=4'),
      reason:
          'printf reads \${#pids[@]} after pids=() cleared it, so the summary '
          'line reported (N/0 legs failed) — the first place an operator '
          'looks when legs fail',
    );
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
    expect(leg, contains('pub_get.sh'));

    final pubGet = File(_pubGetPath).readAsStringSync();
    expect(
      pubGet,
      contains('flutter pub get --offline'),
      reason:
          'a mirror re-resolution moved 237 packages on run 48188323092 and '
          'broke a widget test nobody had touched; resolving offline keeps '
          'the committed pubspec.lock at no proxy cost',
    );
    final offlineAt = pubGet.indexOf('flutter pub get --offline');
    final pubDevAt = pubGet.indexOf('env -u PUB_HOSTED_URL flutter pub get;');
    final mirrorAt = pubGet.lastIndexOf('\nflutter pub get');
    expect(
      pubDevAt,
      greaterThan(offlineAt),
      reason:
          "pub's hosted cache is per source and the committed lock names "
          'pub.dev, so only the pub.dev side can satisfy it. Falling through '
          'to the mirror on a miss re-resolves and brings the bug back — the '
          'pool cache was written by mirror-era runs.',
    );
    expect(
      mirrorAt,
      greaterThan(pubDevAt),
      reason:
          'the mirror re-resolves, so it has to stay the last resort behind a '
          'pub.dev attempt that honours the lock',
    );
  });

  test('check_codegen_drift keeps dart run offline and off the mirror', () {
    final drift = File(_codegenDriftPath).readAsStringSync();
    expect(
      drift,
      contains('env -u PUB_HOSTED_URL dart run --offline build_runner build'),
      reason:
          'with PUB_HOSTED_URL pointing at a mirror, bare `dart run` sees a '
          'source mismatch against pubspec.lock, silently re-resolves '
          'packages, and can pull broken analyzer/builder versions.',
    );
    expect(
      drift,
      contains('env -u PUB_HOSTED_URL flutter gen-l10n'),
      reason:
          'gen-l10n must stay off the mirror so pub never re-resolves '
          'pubspec.lock when CI exports PUB_HOSTED_URL.',
    );
    final dartRunLines = drift
        .split('\n')
        .where((line) => !line.trimLeft().startsWith('#'))
        .where((line) => line.contains('dart run'));
    expect(dartRunLines, isNotEmpty);
    for (final line in dartRunLines) {
      expect(
        line,
        contains('env -u PUB_HOSTED_URL'),
        reason:
            '$line\nEvery dart run invocation in check_codegen_drift.sh must '
            'unset PUB_HOSTED_URL so it honours pubspec.lock.',
      );
      expect(
        line,
        contains('--offline'),
        reason:
            '$line\nEvery dart run invocation in check_codegen_drift.sh must '
            'pass --offline instead of re-resolving against the network.',
      );
    }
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
      'pub_get.sh',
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

  test('coverage instrumentation is a push-only cost', () {
    expect(
      workflow,
      contains("CI_TEST_COVERAGE: \${{ github.event_name != 'pull_request'"),
      reason:
          'instrumenting the suite costs 74% of the test wall clock, and '
          'the PR gate it buys is a 60% floor (~8 points below the ~68% '
          'baseline)',
    );
    expect(fanout, contains('CI_TEST_COVERAGE'));
    expect(fanout, contains('--coverage --coverage-path=coverage/lcov.info'));
  });

  test('the coverage baseline is a ratchet with a floor behind it', () {
    final codecov = File('codecov.yml').readAsStringSync();
    expect(
      codecov,
      contains('target: auto'),
      reason:
          'a fixed 60% target leaves ~8 points below the ~68% baseline and '
          'cannot catch smaller regressions; auto measures against the base '
          'commit instead',
    );
    expect(codecov, contains('threshold: 1%'));
    expect(
      codecov,
      isNot(contains('patch:')),
      reason:
          'PRs upload nothing now, so a patch status can never fire — dead '
          'configuration that reads as a live gate',
    );
    expect(
      workflow,
      contains('check_coverage_gate.sh'),
      reason:
          'a push matching no path in paths: uploads no report, so auto can '
          'fall back to an older baseline; the 60% floor is the backstop',
    );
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
      contains('if: always()'),
      reason:
          'without always() a failed Coverage gate fails the job and skips '
          'the verdict, leaving every output at pass',
    );
  });

  test('the leg logs survive the job', () {
    expect(workflow, contains('ci-leg-logs'));
    expect(workflow, contains('path: .ci-logs/'));
    expect(
      File('.gitignore').readAsStringSync(),
      contains('.ci-logs/'),
      reason: 'the fan-out writes .ci-logs/ into the workspace',
    );
  });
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
