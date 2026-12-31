/// Sync & Services body — cloud sync, AI providers, and network proxy.
library;

import 'package:enjoy_player/core/theme/widgets/settings_row.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/ai_providers_section.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/cloud_sync_section.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/network_section.dart';
import 'package:material_ui/material_ui.dart';

class SyncServicesSectionBody extends StatelessWidget {
  const SyncServicesSectionBody({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CloudSyncSectionBody(),
        SettingsRowDivider(),
        AiProvidersSectionBody(),
        SettingsRowDivider(insetForLeading: false),
        NetworkSectionBody(),
      ],
    );
  }
}
