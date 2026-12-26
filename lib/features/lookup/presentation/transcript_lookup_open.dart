/// Presentation launcher for opening the dictionary / translation sheet from
/// transcript selection.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/lookup/application/transcript_lookup_open.dart';
import 'package:enjoy_player/features/lookup/presentation/lookup_coordinator.dart';

void openTranscriptLookup({
  required WidgetRef ref,
  required BuildContext context,
  required String selectedText,
  required List<TranscriptLine> lines,
  required int lineIndex,
}) {
  final request = buildTranscriptLookupRequest(
    read: ref.read,
    selectedText: selectedText,
    lines: lines,
    lineIndex: lineIndex,
  );
  unawaited(
    ref.read(lookupCoordinatorProvider.notifier).open(context, request),
  );
}
