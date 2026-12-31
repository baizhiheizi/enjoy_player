import 'package:enjoy_player/core/transcript/transcript_density.dart';
import 'package:enjoy_player/core/transcript/transcript_lens_metrics.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/transcript/application/transcript_blur_mode_provider.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_line_tile.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/transcript_settings_overrides.dart';

class _BlurMode extends TranscriptBlurMode {
  _BlurMode(this._initial);
  final bool _initial;

  @override
  bool build() => _initial;
}

Widget transcriptTileHarness({required Widget child}) {
  return ProviderScope(
    overrides: [
      transcriptBlurModeProvider.overrideWith(() => _BlurMode(false)),
      ...transcriptWordPracticeOffOverrides(),
    ],
    child: MaterialApp(
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: child,
          ),
        ),
      ),
    ),
  );
}

TranscriptLineTile _buildTile() => TranscriptLineTile(
  line: const TranscriptLine(text: 'Hello world', startMs: 0, durationMs: 2000),
  mediaId: 'test',
  secondaryText: '你好世界',
  isActive: false,
  inEcho: false,
  groupedInEcho: false,
  selectable: false,
  onTap: () {},
);

Future<double> _measureTileHeight(WidgetTester tester, double width) async {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(transcriptTileHarness(child: _buildTile()));
  return tester.getSize(find.byType(TranscriptLineTile)).height;
}

void main() {
  testWidgets('compact viewport tile is shorter than desktop tile', (
    tester,
  ) async {
    final compact = await _measureTileHeight(tester, 390);
    final desktop = await _measureTileHeight(tester, 1024);
    expect(compact, lessThan(desktop));
  });

  testWidgets('phone line padding uses symmetric 16px horizontal rhythm', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(transcriptTileHarness(child: _buildTile()));

    final expected = const TranscriptLensMetrics.forSurface(
      TranscriptLensSurface.phone,
    ).linePadding(active: false);
    final paddings = tester.widgetList<Padding>(
      find.descendant(
        of: find.byType(TranscriptLineTile),
        matching: find.byType(Padding),
      ),
    );
    expect(paddings.where((p) => p.padding == expected), isNotEmpty);
  });

  testWidgets('TranscriptDensity values differ between compact and desktop', (
    tester,
  ) async {
    late TranscriptDensity compact;
    late TranscriptDensity desktop;

    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      transcriptTileHarness(
        child: Builder(
          builder: (context) {
            compact = transcriptDensityOf(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    tester.view.physicalSize = const Size(1024, 800);
    await tester.pumpWidget(
      transcriptTileHarness(
        child: Builder(
          builder: (context) {
            desktop = transcriptDensityOf(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(compact, isNot(equals(desktop)));
    expect(compact.listVerticalPadding, lessThan(desktop.listVerticalPadding));
    expect(compact.lineInterGap, lessThan(desktop.lineInterGap));
  });
}
