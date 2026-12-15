import 'dart:async';

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_avatar.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/player/application/display_position_provider.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/player_lens_provider.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/player/domain/player_lens.dart';
import 'package:enjoy_player/features/player/presentation/widgets/dock_pill.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_dock_readout.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_dock_record_controls.dart';
import 'package:enjoy_player/features/player/presentation/widgets/transport/transport_meta_row.dart';
import 'package:enjoy_player/features/transcript/application/transcript_line_recording_counts_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_playback_highlight_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child) {
  final scheme = ColorScheme.fromSeed(seedColor: Colors.blue);
  return MaterialApp(
    theme: ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      extensions: [EnjoyThemeTokens.build(scheme)],
    ),
    home: Scaffold(body: Center(child: child)),
  );
}

Finder _diskFinder() => find.descendant(
  of: find.byType(DockRecordRing),
  matching: find.byWidgetPredicate(
    (w) =>
        w is Container &&
        w.decoration is ShapeDecoration &&
        (w.decoration as ShapeDecoration).shape is CircleBorder,
  ),
);

Finder _dotFinder() => find.descendant(
  of: find.byType(DockRecordRing),
  matching: find.byWidgetPredicate(
    (w) => w is Container && w.decoration is BoxDecoration,
  ),
);

Container _disk(WidgetTester tester) => tester.widget<Container>(_diskFinder());

BoxDecoration _dotDecoration(WidgetTester tester) =>
    tester.widget<Container>(_dotFinder()).decoration! as BoxDecoration;

Widget _recordingHost(EchoState echo) {
  final scheme = ColorScheme.fromSeed(seedColor: Colors.blue);
  return ProviderScope(
    overrides: [echoModeProvider.overrideWithValue(echo)],
    child: MaterialApp(
      theme: ThemeData(
        colorScheme: scheme,
        useMaterial3: true,
        extensions: [EnjoyThemeTokens.build(scheme)],
      ),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(body: Center(child: DockRecordingProgress())),
    ),
  );
}

final _readoutCueProvider = NotifierProvider<_ReadoutCueNotifier, int>(
  _ReadoutCueNotifier.new,
);

class _ReadoutCueNotifier extends Notifier<int> {
  @override
  int build() => 2;
}

final _readoutWordProvider = NotifierProvider<_ReadoutWordNotifier, int?>(
  _ReadoutWordNotifier.new,
);

class _ReadoutWordNotifier extends Notifier<int?> {
  @override
  int? build() => null;
}

void main() {
  group('DockReadout', () {
    const mediaId = 'readout-media';

    Future<ProviderContainer> pumpReadout(WidgetTester tester) async {
      final scheme = ColorScheme.fromSeed(seedColor: Colors.blue);
      final container = ProviderContainer(
        overrides: [
          playerLensProvider.overrideWithValue(PlayerLens.listen),
          transcriptLinesForMediaProvider(mediaId).overrideWith(
            (ref) => Stream.value(
              List.generate(
                5,
                (i) => TranscriptLine(
                  text: 'Line $i',
                  startMs: i * 1000,
                  durationMs: 1000,
                ),
              ),
            ),
          ),
          transcriptPlaybackHighlightProvider(mediaId).overrideWith(
            (ref) => (
              cueIndex: ref.watch(_readoutCueProvider),
              wordIndex: ref.watch(_readoutWordProvider),
            ),
          ),
          transcriptLineRecordingCountsProvider(
            mediaId,
          ).overrideWith((ref) => const <int, int>{0: 2}),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: ThemeData(
              colorScheme: scheme,
              useMaterial3: true,
              extensions: [EnjoyThemeTokens.build(scheme)],
            ),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(
              body: Center(
                child: DockReadout(mediaId: mediaId, recording: false),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      return container;
    }

    testWidgets('shows the listen-mode line position and practised count', (
      tester,
    ) async {
      await pumpReadout(tester);

      expect(find.text('Line 3 of 5'), findsOneWidget);
      expect(find.text('1 line practised'), findsOneWidget);
    });

    testWidgets('updates the line position when the cue changes', (
      tester,
    ) async {
      final container = await pumpReadout(tester);

      container.read(_readoutCueProvider.notifier).state = 3;
      await tester.pump();

      expect(find.text('Line 4 of 5'), findsOneWidget);
    });

    testWidgets('does not rebuild on karaoke word ticks', (tester) async {
      final container = await pumpReadout(tester);
      final before = tester.widget<Text>(find.text('Line 3 of 5'));

      container.read(_readoutWordProvider.notifier).state = 4;
      await tester.pump();

      expect(tester.widget<Text>(find.text('Line 3 of 5')), same(before));
    });
  });

  group('DockRecordRing', () {
    testWidgets('paints the "you" disk with the theme shadow', (tester) async {
      final t = EnjoyThemeTokens.build(
        ColorScheme.fromSeed(seedColor: Colors.blue),
      );

      await tester.pumpWidget(
        _host(
          const DockRecordRing(
            diskSize: 50,
            dotShape: DockRecordDotShape.circle,
          ),
        ),
      );

      final decoration = _disk(tester).decoration! as ShapeDecoration;
      expect(decoration.color, t.you);
      expect(decoration.shape, isA<CircleBorder>());
      expect(decoration.shadows, t.shadowRecordButton);
      expect(_disk(tester).constraints?.minWidth, 50);
      expect(_disk(tester).constraints?.minHeight, 50);
    });

    testWidgets('circle dot uses BoxShape.circle', (tester) async {
      await tester.pumpWidget(
        _host(
          const DockRecordRing(
            diskSize: 50,
            dotShape: DockRecordDotShape.circle,
          ),
        ),
      );

      final dot = _dotDecoration(tester);
      expect(dot.shape, BoxShape.circle);
      expect(dot.borderRadius, isNull);
      expect(
        tester.widget<Container>(_dotFinder()).constraints?.minWidth,
        DockRecordRing.dotSize,
      );
    });

    testWidgets('stopSquare dot uses a rounded-rectangle BoxDecoration', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const DockRecordRing(
            diskSize: 50,
            dotShape: DockRecordDotShape.stopSquare,
          ),
        ),
      );

      final dot = _dotDecoration(tester);
      expect(dot.shape, BoxShape.rectangle);
      expect(
        dot.borderRadius,
        const BorderRadius.all(
          Radius.circular(DockRecordRing.stopDotCornerRadius),
        ),
      );
      expect(
        tester.widget<Container>(_dotFinder()).constraints?.minHeight,
        DockRecordRing.dotSize,
      );
    });

    testWidgets('disk size is independent of the fixed dot size', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const DockRecordRing(
            diskSize: 38,
            dotShape: DockRecordDotShape.circle,
          ),
        ),
      );

      expect(_disk(tester).constraints?.minWidth, 38);
      expect(
        tester.widget<Container>(_dotFinder()).constraints?.minWidth,
        DockRecordRing.dotSize,
      );
    });
  });

  group('DockPill', () {
    Widget pill({List<Widget> trailing = const []}) => DockPill(
      icon: EnjoyIcons.play,
      label: 'Play',
      chipColor: const Color(0xFF112233),
      inkColor: const Color(0xFF445566),
      tooltip: 'tooltip',
      onTap: () {},
      width: 150,
      height: 52,
      trailing: trailing,
    );

    Container pillBody(WidgetTester tester) => tester
        .widgetList<Container>(
          find.byWidgetPredicate(
            (w) => w is Container && w.decoration is ShapeDecoration,
          ),
        )
        .first;

    testWidgets('paints the paper stadium with the theme lift shadow', (
      tester,
    ) async {
      final t = EnjoyThemeTokens.build(
        ColorScheme.fromSeed(seedColor: Colors.blue),
      );

      await tester.pumpWidget(_host(pill()));

      final decoration = pillBody(tester).decoration! as ShapeDecoration;
      expect(decoration.color, t.paper);
      expect(decoration.shape, isA<StadiumBorder>());
      expect(decoration.shadows, t.shadowLift);
      expect(tester.getSize(find.byType(DockPill)), const Size(150, 52));
    });

    testWidgets('renders the 36×36 icon chip and the label ramp', (
      tester,
    ) async {
      await tester.pumpWidget(_host(pill()));

      final chip = tester
          .widgetList<Container>(
            find.ancestor(
              of: find.byIcon(EnjoyIcons.play),
              matching: find.byWidgetPredicate((w) => w is Container),
            ),
          )
          .first;
      final chipDecoration = chip.decoration! as BoxDecoration;
      expect(chipDecoration.color, const Color(0xFF112233));
      expect(chipDecoration.shape, BoxShape.circle);
      expect(tester.getSize(find.byIcon(EnjoyIcons.play)).height, 36);

      final icon = tester.widget<Icon>(find.byIcon(EnjoyIcons.play));
      expect(icon.size, 14);
      expect(icon.color, const Color(0xFF445566));

      final label = tester.widget<Text>(find.text('Play'));
      expect(label.maxLines, 1);
      expect(label.overflow, TextOverflow.ellipsis);
      expect(label.style?.fontSize, 14);
      expect(label.style?.fontWeight, FontWeight.w600);
      expect(label.style?.color, const Color(0xFF445566));
    });

    testWidgets('mounts trailing widgets inside the right inset', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(pill(trailing: const [EnjoyKeycap(label: 'Esc')])),
      );

      expect(find.byType(EnjoyKeycap), findsOneWidget);
      expect(
        tester.getRect(find.byType(DockPill)).right -
            tester.getRect(find.byType(EnjoyKeycap)).right,
        12,
      );
    });
  });

  group('DockPillGroup', () {
    Widget group({bool phone = false}) => DockPillGroup(
      phone: phone,
      children: const [
        SizedBox(width: 20, height: 10, key: ValueKey('left')),
        SizedBox(width: 20, height: 30, key: ValueKey('right')),
      ],
    );

    Container groupBody(WidgetTester tester) => tester
        .widgetList<Container>(
          find.byWidgetPredicate(
            (w) => w is Container && w.decoration is ShapeDecoration,
          ),
        )
        .first;

    testWidgets('wraps children in a sunk stadium with 6px separators', (
      tester,
    ) async {
      final t = EnjoyThemeTokens.build(
        ColorScheme.fromSeed(seedColor: Colors.blue),
      );

      await tester.pumpWidget(_host(group()));

      final decoration = groupBody(tester).decoration! as ShapeDecoration;
      expect(decoration.color, t.sunk);
      expect(decoration.shape, isA<StadiumBorder>());
      expect(tester.getSize(find.byType(DockPillGroup)).height, 40);
      expect(
        tester.getRect(find.byKey(const ValueKey('right'))).left -
            tester.getRect(find.byKey(const ValueKey('left'))).right,
        6,
      );
    });

    testWidgets('shrinks the padding on phone', (tester) async {
      await tester.pumpWidget(_host(group(phone: true)));

      expect(tester.getSize(find.byType(DockPillGroup)).height, 38);
    });
  });

  group('DockRecordingProgress', () {
    testWidgets('counts elapsed tenths against the echo loop target', (
      tester,
    ) async {
      await tester.pumpWidget(
        _recordingHost(
          const EchoState(
            active: true,
            startLineIndex: 0,
            endLineIndex: 0,
            startTimeSeconds: 0,
            endTimeSeconds: 4.2,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 2500));

      expect(find.text('Recording · 2.5s of 4.2s'), findsOneWidget);
    });

    testWidgets('clamps the elapsed readout at the loop target', (
      tester,
    ) async {
      await tester.pumpWidget(
        _recordingHost(
          const EchoState(
            active: true,
            startLineIndex: 0,
            endLineIndex: 0,
            startTimeSeconds: 0,
            endTimeSeconds: 4.2,
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 6));

      expect(find.text('Recording · 4.2s of 4.2s'), findsOneWidget);
    });

    testWidgets('falls back to a bare elapsed readout without a loop target', (
      tester,
    ) async {
      await tester.pumpWidget(_recordingHost(EchoState.inactive));
      await tester.pump(const Duration(milliseconds: 1500));

      expect(find.text('1.5'), findsOneWidget);
    });
  });

  group('TransportMetaRow', () {
    testWidgets('sub-second ticks do not rebuild title or readout Text', (
      tester,
    ) async {
      final posCtrl = StreamController<Duration>.broadcast();
      addTearDown(posCtrl.close);
      const PlaybackChrome chrome = (
        mediaId: 'm-meta',
        dexieTargetType: 'Audio',
        mediaType: 'audio',
        mediaTitle: 'Episode One',
        thumbnailUrl: null,
        durationSeconds: 120,
        language: 'en',
      );
      final scheme = ColorScheme.fromSeed(seedColor: Colors.blue);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            displayPositionProvider.overrideWith((_) => posCtrl.stream),
          ],
          child: MaterialApp(
            theme: ThemeData(
              colorScheme: scheme,
              useMaterial3: true,
              extensions: [EnjoyThemeTokens.build(scheme)],
            ),
            home: const Scaffold(body: TransportMetaRow(chrome: chrome)),
          ),
        ),
      );

      posCtrl.add(const Duration(milliseconds: 1100));
      await tester.pump();
      await tester.pump();

      final titleBefore = tester.widget<Text>(find.text('Episode One'));
      final readoutBefore = tester.widget<Text>(find.text('0:01 / 2:00'));

      posCtrl.add(const Duration(milliseconds: 1500));
      await tester.pump();
      await tester.pump();

      expect(
        identical(tester.widget<Text>(find.text('Episode One')), titleBefore),
        isTrue,
      );
      expect(
        identical(tester.widget<Text>(find.text('0:01 / 2:00')), readoutBefore),
        isTrue,
      );

      posCtrl.add(const Duration(milliseconds: 2100));
      await tester.pump();
      await tester.pump();

      expect(
        identical(tester.widget<Text>(find.text('Episode One')), titleBefore),
        isTrue,
      );
      expect(find.text('0:02 / 2:00'), findsOneWidget);
    });
  });
}
