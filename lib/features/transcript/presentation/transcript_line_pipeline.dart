/// Shared per-line transcript tile pipeline: resolve the auto-translate
/// display text, schedule a pending translate request, and build the tile
/// with the lookup / retranslate / seek callbacks.
library;

import 'dart:async';

import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/lookup/presentation/transcript_lookup_open.dart';
import 'package:enjoy_player/features/player/application/player_interactions.dart';
import 'package:enjoy_player/features/transcript/application/auto_translate_controller.dart';
import 'package:enjoy_player/features/transcript/application/auto_translate_line_request_policy.dart';
import 'package:enjoy_player/features/transcript/application/auto_translate_resolved_text.dart';
import 'package:enjoy_player/features/transcript/application/transcript_line_alignment.dart';
import 'package:enjoy_player/features/transcript/domain/auto_translate.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_line_tile.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Values one transcript surface shares across every line tile it builds.
///
/// The anchors stay resolvers so the request policy can short-circuit on
/// eligibility before either is read, and so a schedule re-check reads fresh
/// values ([TranscriptListItemScope]-style holders build this once per
/// surface build, never per row).
final class TranscriptLineTileScope {
  const TranscriptLineTileScope({
    required this.ref,
    required this.mediaId,
    required this.lines,
    required this.secondaryLines,
    required this.matcher,
    required this.autoTranslateActive,
    required this.sourceLanguage,
    required this.targetLanguage,
    required this.autoTranslateCtrl,
    required this.l10n,
    required this.requestScope,
    required this.anchorLineIndex,
    required this.alternateAnchorLineIndex,
    required this.recheckBeforeRequest,
    required this.isMounted,
  });

  final WidgetRef ref;
  final String mediaId;
  final List<TranscriptLine> lines;
  final List<TranscriptLine> secondaryLines;
  final TranscriptSecondaryMatcher matcher;
  final bool autoTranslateActive;
  final String? sourceLanguage;
  final String? targetLanguage;
  final AutoTranslateUiState autoTranslateCtrl;
  final AppLocalizations? l10n;
  final AutoTranslateRequestScope requestScope;

  /// Playback-highlight anchor, read only when a row is eligible.
  final int Function() anchorLineIndex;

  /// Estimated scroll-position anchor resolver, or null for surfaces whose
  /// scope needs no alternate anchor.
  final int? Function()? alternateAnchorLineIndex;

  /// Whether the scheduled request re-checks the policy after the frame;
  /// a surface whose rendered block is its own viewport needs no re-check.
  final bool recheckBeforeRequest;

  final bool Function() isMounted;
}

typedef ResolvedTranscriptLineDisplay = ({
  String? secondaryText,
  bool canRetranslate,
});

/// The built tile plus the resolved display values cache-keying callers need.
typedef TranscriptLineTileResult = ({
  Widget tile,
  String? secondaryText,
  bool canRetranslate,
});

@visibleForTesting
int transcriptLineTileConstructCount = 0;

ResolvedTranscriptLineDisplay prepareTranscriptLineTile({
  required TranscriptLineTileScope scope,
  required int lineIndex,
}) {
  final line = scope.lines[lineIndex];
  final resolved = resolveAutoTranslateTextForDisplay(
    autoTranslateActive: scope.autoTranslateActive,
    primaryLines: scope.lines,
    aiLines: scope.secondaryLines,
    lineIndex: lineIndex,
    sourceLanguage: scope.sourceLanguage,
    targetLanguage: scope.targetLanguage,
    matcher: scope.matcher,
    line: line,
    isLineFailed: scope.autoTranslateCtrl.isLineFailed,
    isLineInFlight: scope.autoTranslateCtrl.isLineInFlight,
    l10nLineFailed: scope.l10n?.subtitlesAutoTranslateLineFailed,
    l10nLinePending: scope.l10n?.subtitlesAutoTranslatePendingLine,
  );
  final secondaryText = resolved.secondaryText;
  final canRetranslate = resolved.canRetranslate;
  final hasSecondaryText =
      secondaryText != null && secondaryText.trim().isNotEmpty;

  if (scope.autoTranslateActive &&
      shouldRequestAutoTranslateLine(
        lineIndex: lineIndex,
        anchorLineIndex: scope.anchorLineIndex(),
        alternateAnchorLineIndex: scope.alternateAnchorLineIndex,
        scope: scope.requestScope,
        isAutoTranslateActive: scope.autoTranslateActive,
        hasSecondaryText: hasSecondaryText,
        isLineFailed: resolved.isFailed,
      )) {
    scheduleAutoTranslateLineRequest(
      isMounted: scope.isMounted,
      shouldRequest: scope.recheckBeforeRequest
          ? () => shouldRequestAutoTranslateLine(
              lineIndex: lineIndex,
              anchorLineIndex: scope.anchorLineIndex(),
              alternateAnchorLineIndex: scope.alternateAnchorLineIndex,
              scope: scope.requestScope,
              isAutoTranslateActive: scope.autoTranslateActive,
              hasSecondaryText: hasSecondaryText,
              isLineFailed: resolved.isFailed,
            )
          : null,
      request: () => scope.ref
          .read(autoTranslateCtrlProvider(scope.mediaId).notifier)
          .requestTranslateLine(lineIndex),
    );
  }

  return (secondaryText: secondaryText, canRetranslate: canRetranslate);
}

Widget constructTranscriptLineTile({
  required TranscriptLineTileScope scope,
  required BuildContext context,
  required int lineIndex,
  required ResolvedTranscriptLineDisplay display,
  required bool isActive,
  required bool inEcho,
  required bool groupedInEcho,
  required bool selectable,
  required bool dimWhenInactive,
  required bool lookupEnabled,
  required bool retranslateEnabled,
  required int lensDistance,
  Set<int>? wavyWordIndexes,
  int? recordingCount,
  double? loopFontSize,
  bool isHighlighted = false,
  VoidCallback? onTapOverride,
  Key? tileKey,
}) {
  final line = scope.lines[lineIndex];
  transcriptLineTileConstructCount++;
  return TranscriptLineTile(
    key: tileKey,
    wavyWordIndexes: wavyWordIndexes,
    line: line,
    lineIndex: lineIndex,
    totalLines: groupedInEcho ? null : scope.lines.length,
    mediaId: scope.mediaId,
    secondaryText: display.secondaryText,
    isActive: isActive,
    inEcho: inEcho,
    groupedInEcho: groupedInEcho,
    selectable: selectable,
    recordingCount: recordingCount,
    loopFontSize: loopFontSize,
    lensDistance: lensDistance,
    dimWhenInactive: dimWhenInactive,
    isHighlighted: isHighlighted,
    onLookupRequested: lookupEnabled
        ? (t) => openTranscriptLookup(
            ref: scope.ref,
            context: context,
            selectedText: t,
            lines: scope.lines,
            lineIndex: lineIndex,
          )
        : null,
    onRetranslateSecondary: retranslateEnabled && display.canRetranslate
        ? () => unawaited(
            scope.ref
                .read(autoTranslateCtrlProvider(scope.mediaId).notifier)
                .retranslateLine(lineIndex),
          )
        : null,
    onTap:
        onTapOverride ??
        () => scope.ref
            .read(playerInteractionsProvider)
            .seekToLine(line, lineIndex),
  );
}

TranscriptLineTileResult buildTranscriptLineTile({
  required TranscriptLineTileScope scope,
  required BuildContext context,
  required int lineIndex,
  required bool isActive,
  required bool inEcho,
  required bool groupedInEcho,
  required bool selectable,
  required bool dimWhenInactive,
  required bool lookupEnabled,
  required bool retranslateEnabled,
  required int lensDistance,
  Set<int>? wavyWordIndexes,
  int? recordingCount,
  double? loopFontSize,
  bool isHighlighted = false,
  VoidCallback? onTapOverride,
  Key? tileKey,
}) {
  final display = prepareTranscriptLineTile(scope: scope, lineIndex: lineIndex);
  final tile = constructTranscriptLineTile(
    scope: scope,
    context: context,
    lineIndex: lineIndex,
    display: display,
    isActive: isActive,
    inEcho: inEcho,
    groupedInEcho: groupedInEcho,
    selectable: selectable,
    dimWhenInactive: dimWhenInactive,
    lookupEnabled: lookupEnabled,
    retranslateEnabled: retranslateEnabled,
    lensDistance: lensDistance,
    wavyWordIndexes: wavyWordIndexes,
    recordingCount: recordingCount,
    loopFontSize: loopFontSize,
    isHighlighted: isHighlighted,
    onTapOverride: onTapOverride,
    tileKey: tileKey,
  );
  return (
    tile: tile,
    secondaryText: display.secondaryText,
    canRetranslate: display.canRetranslate,
  );
}
