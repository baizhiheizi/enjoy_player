/// Per-line tile construction and reuse cache for the echo region card.
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/transcript/application/auto_translate_controller.dart';
import 'package:enjoy_player/features/transcript/application/auto_translate_line_request_policy.dart';
import 'package:enjoy_player/features/transcript/application/transcript_line_alignment.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_line_pipeline.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

typedef EchoTileInputs = ({
  TranscriptLine line,
  bool isActive,
  String? secondaryText,
  bool canRetranslate,
  Set<int>? wavyWordIndexes,
  int? recordingCount,
  double loopFontSize,
});

typedef EchoTileCacheEntry = ({EchoTileInputs inputs, Widget tile});

class EchoRegionTileCache {
  final Map<int, EchoTileCacheEntry> _byLineIndex = {};

  EchoTileCacheEntry? at(int lineIndex) => _byLineIndex[lineIndex];

  void store(int lineIndex, EchoTileCacheEntry entry) =>
      _byLineIndex[lineIndex] = entry;

  void clear() => _byLineIndex.clear();
}

int _blockScopeAnchorLineIndex() => 0;

List<Widget> buildEchoRegionTiles({
  required WidgetRef ref,
  required BuildContext context,
  required String mediaId,
  required List<TranscriptLine> lines,
  required List<TranscriptLine> secondaryLines,
  required TranscriptSecondaryMatcher matcher,
  required EchoState echo,
  required int activeCueIndex,
  required bool autoTranslateActive,
  required String? autoTranslateSourceLanguage,
  required String? autoTranslateTargetLanguage,
  required Map<int, Set<int>>? wavyByLine,
  required Map<int, int>? lineRecordingCounts,
  required double loopFontSize,
  required double loopLineGap,
  required bool reuseUnchangedTiles,
  required EchoRegionTileCache cache,
}) {
  final scope = TranscriptLineTileScope(
    ref: ref,
    mediaId: mediaId,
    lines: lines,
    secondaryLines: secondaryLines,
    matcher: matcher,
    autoTranslateActive: autoTranslateActive,
    sourceLanguage: autoTranslateSourceLanguage,
    targetLanguage: autoTranslateTargetLanguage,
    autoTranslateCtrl: ref.read(autoTranslateCtrlProvider(mediaId)),
    l10n: AppLocalizations.of(context),
    requestScope: AutoTranslateRequestScope.block,
    anchorLineIndex: _blockScopeAnchorLineIndex,
    alternateAnchorLineIndex: null,
    recheckBeforeRequest: false,
    isMounted: () => ref.context.mounted,
  );
  final lineWidgets = <Widget>[];
  for (var i = echo.startLineIndex; i <= echo.endLineIndex; i++) {
    final isActive = i == activeCueIndex;
    final display = prepareTranscriptLineTile(scope: scope, lineIndex: i);

    final inputs = (
      line: lines[i],
      isActive: isActive,
      secondaryText: display.secondaryText,
      canRetranslate: display.canRetranslate,
      wavyWordIndexes: wavyByLine?[i],
      recordingCount: lineRecordingCounts?[i],
      loopFontSize: loopFontSize,
    );
    final cached = reuseUnchangedTiles ? cache.at(i) : null;
    if (cached != null && cached.inputs == inputs) {
      lineWidgets.add(cached.tile);
      continue;
    }

    final tile = constructTranscriptLineTile(
      scope: scope,
      context: context,
      lineIndex: i,
      display: display,
      isActive: isActive,
      inEcho: true,
      groupedInEcho: true,
      selectable: true,
      dimWhenInactive: false,
      lookupEnabled: true,
      retranslateEnabled: true,
      lensDistance: 0,
      wavyWordIndexes: wavyByLine?[i],
      recordingCount: lineRecordingCounts?[i],
      loopFontSize: loopFontSize,
      tileKey: ValueKey<String>('echo-line-$i'),
    );

    final entry = i == echo.endLineIndex
        ? tile
        : Padding(
            padding: EdgeInsets.only(bottom: loopLineGap),
            child: tile,
          );
    if (reuseUnchangedTiles) {
      cache.store(i, (inputs: inputs, tile: entry));
    }
    lineWidgets.add(entry);
  }
  return lineWidgets;
}
