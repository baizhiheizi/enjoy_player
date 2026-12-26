import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:enjoy_player/features/shadow_reading/application/echo_pitch_analysis_service.dart';
import 'package:enjoy_player/features/shadow_reading/data/echo_segment_pcm_extractor.dart';
import 'package:enjoy_player/features/shadow_reading/domain/echo_region_analysis.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/pitch_contour_section.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/pitch_contour_skeleton.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _CountingPipeline implements EchoPitchPipeline {
  int refCalls = 0;
  int userCalls = 0;
  Completer<EchoRegionAnalysisResult>? userGate;

  @override
  Future<EchoRegionAnalysisResult> analyzeSegment({
    required String mediaPath,
    required double startSec,
    required double endSec,
    EchoPcmCancelToken? token,
  }) async {
    refCalls++;
    return EchoRegionAnalysisResult(
      points: const [EchoRegionSeriesPoint(t: 0, ampRef: 0.5, pitchRefHz: 200)],
      durationSeconds: endSec - startSec,
      sampleRate: 16000,
    );
  }

  @override
  Future<EchoRegionAnalysisResult> analyzeFile({
    required String mediaPath,
    EchoPcmCancelToken? token,
  }) async {
    userCalls++;
    if (userGate != null) return userGate!.future;
    return const EchoRegionAnalysisResult(
      points: [EchoRegionSeriesPoint(t: 0, ampRef: 0.2, pitchRefHz: 180)],
      durationSeconds: 1.0,
      sampleRate: 16000,
    );
  }
}

class _NullReturningAnalysisService extends EchoPitchAnalysisService {
  _NullReturningAnalysisService() : super(pipeline: _CountingPipeline());

  bool returnNullReference = false;
  bool returnNullUser = false;

  @override
  Future<EchoRegionAnalysisResult?> analyzeReference({
    required String mediaPath,
    required double startSec,
    required double endSec,
  }) async {
    if (returnNullReference) return null;
    return EchoRegionAnalysisResult(
      points: const [EchoRegionSeriesPoint(t: 0, ampRef: 0.5, pitchRefHz: 200)],
      durationSeconds: endSec - startSec,
      sampleRate: 16000,
    );
  }

  @override
  Future<EchoRegionAnalysisResult?> analyzeUser({
    required String mediaPath,
  }) async {
    if (returnNullUser) return null;
    return const EchoRegionAnalysisResult(
      points: [EchoRegionSeriesPoint(t: 0, ampRef: 0.2, pitchRefHz: 180)],
      durationSeconds: 1.0,
      sampleRate: 16000,
    );
  }
}

Widget _wrap({
  required Widget child,
  required EchoPitchAnalysisService service,
}) {
  return ProviderScope(
    overrides: [echoPitchAnalysisServiceProvider.overrideWithValue(service)],
    child: MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('expanding with selectedRecordingPath calls analyzeUser once', (
    tester,
  ) async {
    final pipeline = _CountingPipeline()
      ..userGate = Completer<EchoRegionAnalysisResult>();
    final service = EchoPitchAnalysisService(pipeline: pipeline);

    await tester.pumpWidget(
      _wrap(
        service: service,
        child: const PitchContourSection(
          mediaPath: '/tmp/a.wav',
          startSec: 0,
          endSec: 4,
          selectedRecordingPath: '/tmp/user.wav',
          selectedRecordingDurationMs: 1000,
          expanded: true,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(pipeline.refCalls, 1);
    expect(pipeline.userCalls, 1);

    pipeline.userGate!.complete(
      const EchoRegionAnalysisResult(
        points: [EchoRegionSeriesPoint(t: 0, ampRef: 0.2, pitchRefHz: 180)],
        durationSeconds: 1.0,
        sampleRate: 16000,
      ),
    );
    await tester.pumpAndSettle();
    expect(pipeline.userCalls, 1);
  });

  testWidgets(
    'simultaneous media, recording, and expand update loads each once',
    (tester) async {
      final pipeline = _CountingPipeline();
      final service = EchoPitchAnalysisService(pipeline: pipeline);
      var mediaPath = '/tmp/a.wav';
      String? userPath;
      bool? expanded = false;
      late StateSetter setParentState;

      await tester.pumpWidget(
        _wrap(
          service: service,
          child: StatefulBuilder(
            builder: (context, setState) {
              setParentState = setState;
              return PitchContourSection(
                mediaPath: mediaPath,
                startSec: 0,
                endSec: 4,
                selectedRecordingPath: userPath,
                selectedRecordingDurationMs: userPath == null ? null : 1000,
                expanded: expanded,
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(pipeline.refCalls, 0);
      expect(pipeline.userCalls, 0);

      setParentState(() {
        mediaPath = '/tmp/b.wav';
        userPath = '/tmp/u1.wav';
        expanded = true;
      });
      await tester.pumpAndSettle();
      expect(pipeline.refCalls, 1);
      expect(pipeline.userCalls, 1);

      setParentState(() {
        expanded = null;
      });
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('null reference or user analysis clears loading indicators', (
    tester,
  ) async {
    final service = _NullReturningAnalysisService()..returnNullReference = true;

    await tester.pumpWidget(
      _wrap(
        service: service,
        child: const PitchContourSection(
          mediaPath: '/tmp/a.wav',
          startSec: 0,
          endSec: 4,
          selectedRecordingPath: '/tmp/u.wav',
          selectedRecordingDurationMs: 1000,
          expanded: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PitchContourChartSkeleton), findsNothing);
    expect(find.text('Analyzing pitch…'), findsNothing);

    final userNullService = _NullReturningAnalysisService()
      ..returnNullUser = true;
    await tester.pumpWidget(
      _wrap(
        service: userNullService,
        child: const PitchContourSection(
          key: ValueKey('user-null'),
          mediaPath: '/tmp/b.wav',
          startSec: 0,
          endSec: 4,
          selectedRecordingPath: '/tmp/u2.wav',
          selectedRecordingDurationMs: 1000,
          expanded: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });
}
