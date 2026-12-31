import 'package:enjoy_player/core/routing/app_router.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_controller.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/application/craft_hotkey_commands.dart';
import 'package:enjoy_player/features/hotkeys/application/hotkey_command.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

final class _SpyCraftController extends CraftEntriesController {
  _SpyCraftController({
    this.focusedId = 'entry-1',
    this.takeAvailable = true,
    this.startingId,
  });

  final String? focusedId;
  final bool takeAvailable;
  final String? startingId;

  var _togglePlayCalls = 0;
  var _toggleRecordingCalls = 0;
  var _playRecordingCalls = 0;
  var _requestAssessmentCalls = 0;

  int togglePlayCalls() => _togglePlayCalls;
  int toggleRecordingCalls() => _toggleRecordingCalls;
  int playRecordingCalls() => _playRecordingCalls;
  int requestAssessmentCalls() => _requestAssessmentCalls;

  @override
  CraftEntriesState build() => CraftEntriesState(
    focusedEntryId: focusedId,
    startingEchoEntryId: startingId,
  );

  @override
  Future<void> toggleFocusedPlay() async {
    _togglePlayCalls++;
  }

  @override
  Future<void> toggleFocusedMiniEcho() async {
    _toggleRecordingCalls++;
  }

  @override
  Future<void> toggleFocusedTakePlayback() async {
    _playRecordingCalls++;
  }

  @override
  void requestFocusedAssessment() {
    _requestAssessmentCalls++;
  }

  @override
  bool hasTakeFor(String entryId) => takeAvailable;

  @override
  bool hasViewableAssessmentFor(String entryId) => takeAvailable;
}

void main() {
  test('craftHotkeyPathApplies only matches the workbench routes', () {
    expect(craftHotkeyPathApplies('/craft'), isTrue);
    expect(craftHotkeyPathApplies('/player/abc/craft'), isTrue);
    expect(craftHotkeyPathApplies('/craft/history'), isFalse);
    expect(craftHotkeyPathApplies('/library'), isFalse);
    expect(craftHotkeyPathApplies('/player/abc'), isFalse);
    expect(craftHotkeyPathApplies('/crafty'), isFalse);
  });

  test('registry exposes the four craft commands in order', () {
    expect(craftHotkeyCommands.map((c) => c.actionId).toList(), [
      'craft.togglePlay',
      'craft.toggleRecording',
      'craft.playRecording',
      'craft.toggleAssessment',
    ]);
  });

  Future<({ProviderContainer container, _SpyCraftController spy})> harness(
    WidgetTester tester, {
    required String initialLocation,
    String? focusedId = 'entry-1',
    bool takeAvailable = true,
    String? startingId,
  }) async {
    final spy = _SpyCraftController(
      focusedId: focusedId,
      takeAvailable: takeAvailable,
      startingId: startingId,
    );
    final router = GoRouter(
      initialLocation: initialLocation,
      routes: [
        GoRoute(
          path: '/craft',
          builder: (context, state) => const SizedBox.shrink(),
        ),
        GoRoute(
          path: '/library',
          builder: (context, state) => const SizedBox.shrink(),
        ),
      ],
    );
    addTearDown(router.dispose);
    final container = ProviderContainer(
      overrides: [
        appRouterProvider.overrideWithValue(router),
        craftEntriesControllerProvider.overrideWith(() => spy),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    return (container: container, spy: spy);
  }

  HotkeyCommand commandFor(String id) =>
      craftHotkeyCommands.where((c) => c.actionId == id).first;

  testWidgets('on /craft with a focused entry every command can execute', (
    tester,
  ) async {
    final h = await harness(tester, initialLocation: '/craft');
    final ctx = HotkeyCtx(read: h.container.read);
    for (final command in craftHotkeyCommands) {
      expect(command.canExecute(ctx), isTrue, reason: command.actionId);
    }

    commandFor('craft.togglePlay').execute(ctx);
    commandFor('craft.toggleRecording').execute(ctx);
    commandFor('craft.playRecording').execute(ctx);
    commandFor('craft.toggleAssessment').execute(ctx);
    await tester.pump();

    expect(h.spy.togglePlayCalls(), 1);
    expect(h.spy.toggleRecordingCalls(), 1);
    expect(h.spy.playRecordingCalls(), 1);
    expect(h.spy.requestAssessmentCalls(), 1);
  });

  testWidgets('off the craft route no command applies', (tester) async {
    final h = await harness(tester, initialLocation: '/library');
    final ctx = HotkeyCtx(read: h.container.read);
    for (final command in craftHotkeyCommands) {
      expect(command.canExecute(ctx), isFalse, reason: command.actionId);
    }
  });

  testWidgets('without a focused entry no command applies', (tester) async {
    final h = await harness(tester, initialLocation: '/craft', focusedId: null);
    final ctx = HotkeyCtx(read: h.container.read);
    for (final command in craftHotkeyCommands) {
      expect(command.canExecute(ctx), isFalse, reason: command.actionId);
    }
  });

  testWidgets('while a take is starting only R (cancel) applies', (
    tester,
  ) async {
    final h = await harness(
      tester,
      initialLocation: '/craft',
      startingId: 'entry-1',
    );
    final ctx = HotkeyCtx(read: h.container.read);
    expect(commandFor('craft.togglePlay').canExecute(ctx), isFalse);
    expect(commandFor('craft.toggleRecording').canExecute(ctx), isTrue);
    expect(commandFor('craft.playRecording').canExecute(ctx), isFalse);
    expect(commandFor('craft.toggleAssessment').canExecute(ctx), isFalse);

    commandFor('craft.toggleRecording').execute(ctx);
    await tester.pump();
    expect(h.spy.toggleRecordingCalls(), 1);
  });

  testWidgets('without a retained take G and V fall through', (tester) async {
    final h = await harness(
      tester,
      initialLocation: '/craft',
      takeAvailable: false,
    );
    final ctx = HotkeyCtx(read: h.container.read);
    expect(commandFor('craft.togglePlay').canExecute(ctx), isTrue);
    expect(commandFor('craft.toggleRecording').canExecute(ctx), isTrue);
    expect(commandFor('craft.playRecording').canExecute(ctx), isFalse);
    expect(commandFor('craft.toggleAssessment').canExecute(ctx), isFalse);
  });
}
