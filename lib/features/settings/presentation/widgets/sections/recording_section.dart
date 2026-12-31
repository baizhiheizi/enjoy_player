/// Recording (microphone) row body and adaptive picker.
library;

import 'dart:async';

import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_option_row.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_selection_controls.dart';
import 'package:enjoy_player/core/theme/widgets/settings_row.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_header.dart';
import 'package:enjoy_player/features/shadow_reading/application/recording_input_device_controller.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class RecordingSectionBody extends ConsumerWidget {
  const RecordingSectionBody({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(recordingInputDeviceCtrlProvider).value;
    final selected = state?.selectedDevice;
    final autoPicked = state?.autoPicked ?? true;

    final String? subtitle;
    final String? badgeLabel;
    if (state == null || state.devices.isEmpty) {
      subtitle = l10n.settingsRecordingMicEmpty;
      badgeLabel = null;
    } else if (autoPicked) {
      subtitle = selected != null
          ? l10n.settingsRecordingMicAuto(selected.label)
          : l10n.settingsRecordingMicAutoNoDevice;
      badgeLabel = l10n.settingsRecordingMicAutoShort;
    } else if (selected != null) {
      subtitle = null;
      badgeLabel = selected.label;
    } else {
      subtitle = l10n.settingsRecordingMicEmpty;
      badgeLabel = null;
    }

    return SettingsRow(
      leadingIcon: EnjoyIcons.mic,
      title: l10n.settingsRecordingMicTitle,
      subtitle: subtitle,
      valueBadge: badgeLabel == null
          ? null
          : SettingsValuePill(label: badgeLabel),
      onTap: () => unawaited(showRecordingMicPicker(context, ref)),
    );
  }
}

/// Opens an adaptive microphone picker and refreshes devices without blocking.
Future<void> showRecordingMicPicker(BuildContext context, WidgetRef ref) {
  return showEnjoyAdaptiveSheet<void>(
    context: context,
    builder: (_) => const _RecordingMicPickerBody(),
  );
}

class _RecordingMicPickerBody extends ConsumerStatefulWidget {
  const _RecordingMicPickerBody();

  @override
  ConsumerState<_RecordingMicPickerBody> createState() =>
      _RecordingMicPickerBodyState();
}

class _RecordingMicPickerBodyState
    extends ConsumerState<_RecordingMicPickerBody> {
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_refreshDevices());
    });
  }

  Future<void> _refreshDevices() async {
    if (!mounted) return;
    setState(() => _refreshing = true);
    try {
      await ref.read(recordingInputDeviceCtrlProvider.notifier).refresh();
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _apply(String? deviceId) async {
    await ref
        .read(recordingInputDeviceCtrlProvider.notifier)
        .selectDeviceId(deviceId);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final mq = MediaQuery.of(context);
    final compact = mq.size.width < t.breakpointCompact;
    final state = ref.watch(recordingInputDeviceCtrlProvider).value;
    final devices = state?.devices ?? const [];
    final selectedId = state?.selectedId;
    final autoPicked = state?.autoPicked ?? true;
    final groupValue = autoPicked ? null : selectedId;
    final bottomInset = compact ? mq.padding.bottom : 0.0;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: compact ? double.infinity : t.modalMaxWidth,
        maxHeight: mq.size.height * (compact ? 0.72 : 0.75),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (compact)
            SheetHeader(title: l10n.settingsRecordingMicDialogTitle)
          else
            Padding(
              padding: EdgeInsets.fromLTRB(
                t.space24,
                t.space20,
                t.space16,
                t.space12,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.settingsRecordingMicDialogTitle,
                      style: enjoyDisplayStyle(
                        context,
                        size: 22,
                        color: t.ink,
                        height: 1.2,
                      ),
                    ),
                  ),
                  if (_refreshing) ...[
                    LoadingIcon(size: 16, strokeWidth: 2, color: t.ink3),
                    SizedBox(width: t.space8),
                  ],
                  EnjoyIconButton(
                    icon: EnjoyIcons.close,
                    variant: EnjoyButtonVariant.ghost,
                    size: 36,
                    tooltip: MaterialLocalizations.of(context).closeButtonLabel,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                t.space12,
                0,
                t.space12,
                t.space16 + bottomInset,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  EnjoyOptionRow(
                    title: l10n.settingsRecordingMicAutoOption,
                    selected: groupValue == null,
                    showSelectedCheck: false,
                    leading: EnjoyRadioDot(selected: groupValue == null),
                    onTap: () => unawaited(_apply(null)),
                  ),
                  if (devices.isEmpty)
                    EnjoyOptionRow(
                      title: l10n.settingsRecordingMicEmpty,
                      enabled: false,
                      showSelectedCheck: false,
                    )
                  else
                    for (final d in devices)
                      EnjoyOptionRow(
                        title: d.label,
                        selected: groupValue == d.id,
                        showSelectedCheck: false,
                        leading: EnjoyRadioDot(selected: groupValue == d.id),
                        onTap: () => unawaited(_apply(d.id)),
                      ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
