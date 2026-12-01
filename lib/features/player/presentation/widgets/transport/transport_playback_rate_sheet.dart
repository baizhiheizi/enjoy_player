/// The dock's playback-rate preset bottom sheet.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_option_row.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_header.dart';
import 'package:enjoy_player/features/player/application/player_preferences_provider.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_dock_transport_buttons.dart'
    show formatRateCore;
import 'package:enjoy_player/features/player/presentation/widgets/transport/transport_playback_rate.dart'
    show kPlaybackRatePresets, playbackRatesEqual;
import 'package:enjoy_player/l10n/app_localizations.dart';

/// Opens the speed-preset sheet; resolves when the sheet closes.
Future<void> showPlaybackRateSheet({
  required BuildContext context,
  required WidgetRef ref,
}) {
  final t = EnjoyThemeTokens.of(context);
  return showEnjoySheet<void>(
    context: context,
    builder: (sheetCtx) {
      final rate = ref.read(
        playerPreferencesCtrlProvider.select((p) => p.playbackRate),
      );
      final l10n = AppLocalizations.of(sheetCtx)!;
      return SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SheetHeader(title: l10n.speed),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: t.space12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final option in kPlaybackRatePresets)
                      EnjoyOptionRow(
                        title: l10n.playbackRateTimes(formatRateCore(option)),
                        titleStyle: enjoyMonoStyle(
                          sheetCtx,
                          size: 14.5,
                          weight: playbackRatesEqual(option, rate)
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: t.ink,
                        ),
                        selected: playbackRatesEqual(option, rate),
                        onTap: () {
                          unawaited(
                            ref
                                .read(playerPreferencesCtrlProvider.notifier)
                                .setPlaybackRate(option),
                          );
                          Navigator.pop(sheetCtx);
                        },
                      ),
                  ],
                ),
              ),
              SizedBox(height: t.space16),
            ],
          ),
        ),
      );
    },
  );
}
