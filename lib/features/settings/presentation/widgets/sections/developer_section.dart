/// Developer row body — API base URL editors + AI playground (debug builds).
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_icon_tile.dart';
import 'package:enjoy_player/core/theme/widgets/settings_row.dart';
import 'package:enjoy_player/features/settings/application/api_endpoint_settings_provider.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class DeveloperSectionBody extends ConsumerWidget {
  const DeveloperSectionBody({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DeveloperDisclosureRow(
          icon: EnjoyIcons.server,
          title: l10n.settingsApiBaseUrl,
          subtitle: l10n.settingsApiBaseUrlHint,
          children: [
            _BaseUrlEditor(
              hint: l10n.settingsApiBaseUrlHint,
              saveLabel: l10n.settingsApiBaseUrlSave,
              savedNotice: l10n.settingsApiBaseUrlSaved,
              loadUrl: () => ref.read(apiBaseUrlProvider.future),
              saveUrl: (url) =>
                  ref.read(apiBaseUrlProvider.notifier).setBaseUrl(url),
            ),
          ],
        ),
        const SettingsRowDivider(),
        _DeveloperDisclosureRow(
          icon: EnjoyIcons.robot,
          title: l10n.settingsAiApiBaseUrl,
          subtitle: l10n.settingsAiApiBaseUrlHint,
          children: [
            _BaseUrlEditor(
              hint: l10n.settingsAiApiBaseUrlHint,
              saveLabel: l10n.settingsAiApiBaseUrlSave,
              savedNotice: l10n.settingsApiBaseUrlSaved,
              loadUrl: () => ref.read(aiApiBaseUrlProvider.future),
              saveUrl: (url) =>
                  ref.read(aiApiBaseUrlProvider.notifier).setBaseUrl(url),
              resetAction: _BaseUrlResetAction(
                label: l10n.settingsAiApiBaseUrlUseDefault,
                notice: l10n.settingsAiApiBaseUrlCleared,
                run: () async {
                  await ref.read(aiApiBaseUrlProvider.notifier).clearOverride();
                },
              ),
            ),
          ],
        ),
        const SettingsRowDivider(),
        SettingsRow(
          leadingIcon: EnjoyIcons.lab,
          title: l10n.settingsAiPlaygroundTileTitle,
          subtitle: l10n.settingsAiPlaygroundTileSubtitle,
          onTap: () => context.push('/settings/ai-playground'),
        ),
      ],
    );
  }
}

class _DeveloperDisclosureRow extends StatefulWidget {
  const _DeveloperDisclosureRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.children,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  State<_DeveloperDisclosureRow> createState() =>
      _DeveloperDisclosureRowState();
}

class _DeveloperDisclosureRowState extends State<_DeveloperDisclosureRow> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final duration = enjoyMotionDuration(context, t.motionStandard);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EnjoyPressable(
          onTap: () => setState(() => _expanded = !_expanded),
          pressedScale: 0.992,
          borderRadius: BorderRadius.circular(t.radiusMd),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: kSettingsRowHorizontalPadding,
                vertical: t.space12,
              ),
              child: Row(
                children: [
                  EnjoyIconTile(
                    icon: widget.icon,
                    size: kSettingsRowLeadingSize,
                  ),
                  const SizedBox(width: kSettingsRowLeadingGap),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.title,
                          style: tt.titleMedium?.copyWith(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w500,
                            color: t.ink,
                          ),
                        ),
                        SizedBox(height: t.space4 / 2),
                        Text(
                          widget.subtitle,
                          style: tt.bodySmall?.copyWith(color: t.ink2),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: t.space8),
                  AnimatedRotation(
                    turns: _expanded ? 0.5 : 0,
                    duration: duration,
                    curve: Curves.easeOutCubic,
                    child: Icon(
                      EnjoyIcons.chevronDown,
                      size: 18,
                      color: t.ink3,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: duration,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _expanded
              ? Padding(
                  padding: EdgeInsets.fromLTRB(
                    kSettingsRowHorizontalPadding,
                    t.space8,
                    kSettingsRowHorizontalPadding,
                    t.space16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: widget.children,
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

class _BaseUrlResetAction {
  const _BaseUrlResetAction({
    required this.label,
    required this.notice,
    required this.run,
  });

  final String label;
  final String notice;
  final Future<void> Function() run;
}

class _BaseUrlEditor extends ConsumerStatefulWidget {
  const _BaseUrlEditor({
    required this.hint,
    required this.saveLabel,
    required this.savedNotice,
    required this.loadUrl,
    required this.saveUrl,
    this.resetAction,
  });

  final String hint;
  final String saveLabel;
  final String savedNotice;
  final Future<String> Function() loadUrl;
  final Future<void> Function(String url) saveUrl;
  final _BaseUrlResetAction? resetAction;

  @override
  ConsumerState<_BaseUrlEditor> createState() => _BaseUrlEditorState();
}

class _BaseUrlEditorState extends ConsumerState<_BaseUrlEditor> {
  late final TextEditingController _controller;
  bool _loaded = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final url = await widget.loadUrl();
      if (mounted) {
        _controller.text = url;
        setState(() => _loaded = true);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await widget.saveUrl(_controller.text);
      if (mounted) {
        AppNotice.success(context, widget.savedNotice);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _reset() async {
    final action = widget.resetAction!;
    setState(() => _saving = true);
    try {
      await action.run();
      final url = await widget.loadUrl();
      if (mounted) {
        _controller.text = url;
        AppNotice.success(context, action.notice);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final action = widget.resetAction;
    final saveButton = EnjoyButton.primary(
      size: EnjoyButtonSize.small,
      onPressed: (!_loaded || _saving) ? null : _save,
      child: _saving
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Builder(
                  builder: (ctx) => LoadingIcon(
                    size: 15,
                    strokeWidth: 2,
                    color: IconTheme.of(ctx).color ?? t.onPrimary,
                  ),
                ),
                SizedBox(width: t.space8),
                Text(widget.saveLabel),
              ],
            )
          : Text(widget.saveLabel),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _controller,
          enabled: _loaded && !_saving,
          decoration: InputDecoration(hintText: widget.hint),
          keyboardType: TextInputType.url,
          autocorrect: false,
        ),
        SizedBox(height: t.space12),
        Wrap(
          spacing: t.space8,
          runSpacing: t.space8,
          children: [
            saveButton,
            if (action != null)
              EnjoyButton.secondary(
                size: EnjoyButtonSize.small,
                onPressed: (!_loaded || _saving) ? null : _reset,
                child: Text(action.label),
              ),
          ],
        ),
      ],
    );
  }
}
