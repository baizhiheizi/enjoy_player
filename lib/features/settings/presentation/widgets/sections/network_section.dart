/// Network section body — proxy mode, manual address, effective proxy,
/// and connectivity test.
library;

import 'package:enjoy_player/core/network/proxy/proxy_config.dart';
import 'package:enjoy_player/core/network/proxy/proxy_probe.dart';
import 'package:enjoy_player/core/network/proxy/proxy_providers.dart';
import 'package:enjoy_player/core/network/proxy/resolved_proxy.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_icon_tile.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_segmented_control.dart';
import 'package:enjoy_player/core/theme/widgets/settings_row.dart';
import 'package:enjoy_player/features/settings/application/api_endpoint_settings_provider.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const String _kYoutubeProbeUrl = 'https://www.youtube.com/generate_204';

class NetworkSectionBody extends ConsumerStatefulWidget {
  const NetworkSectionBody({super.key});

  @override
  ConsumerState<NetworkSectionBody> createState() => _NetworkSectionBodyState();
}

class _NetworkSectionBodyState extends ConsumerState<NetworkSectionBody> {
  final TextEditingController _urlController = TextEditingController();
  bool _urlSeeded = false;
  bool _showUrlError = false;
  bool _testing = false;
  List<ProxyProbeResult> _results = const [];

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _selectMode(ProxyMode mode) async {
    setState(() => _showUrlError = false);
    final saved = ref.read(networkProxySettingsProvider).asData?.value;
    final url = saved?.url.isNotEmpty == true
        ? saved!.url
        : _urlController.text.trim();
    await ref
        .read(networkProxySettingsProvider.notifier)
        .save(ProxyConfig(mode: mode, url: url));
  }

  Future<void> _saveManual(AppLocalizations l10n) async {
    final url = _urlController.text.trim();
    if (parseManualProxyUrl(url) == null) {
      setState(() => _showUrlError = true);
      return;
    }
    setState(() => _showUrlError = false);
    await ref
        .read(networkProxySettingsProvider.notifier)
        .save(ProxyConfig(mode: ProxyMode.manual, url: url));
    if (mounted) AppNotice.success(context, l10n.settingsNetworkProxySaved);
  }

  Future<void> _runTest(AppLocalizations l10n) async {
    setState(() {
      _testing = true;
      _results = const [];
    });
    try {
      final apiBase = await ref.read(apiBaseUrlProvider.future);
      final results = await probeConnectivity(
        coordinator: ref.read(systemProxyCoordinatorProvider),
        targets: [
          ProxyProbeTarget(
            label: l10n.settingsNetworkTestApi,
            uri: Uri.parse(apiBase),
          ),
          ProxyProbeTarget(
            label: l10n.settingsNetworkTestYoutube,
            uri: Uri.parse(_kYoutubeProbeUrl),
          ),
        ],
      );
      if (mounted) setState(() => _results = results);
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  String _effectiveLabel(AppLocalizations l10n, ResolvedProxy resolved) {
    if (resolved.blocked) return l10n.settingsNetworkProxyUrlInvalid;
    final endpoint = resolved.http ?? resolved.https;
    if (endpoint == null) return l10n.settingsNetworkEffectiveDirect;
    return l10n.settingsNetworkEffectiveProxy(
      endpoint.toString(),
      resolved.source,
    );
  }

  String _localizedRoute(AppLocalizations l10n, String rawRoute) {
    if (rawRoute == 'DIRECT') return l10n.settingsNetworkProxyModeDirect;
    if (rawRoute.startsWith('PROXY ')) return rawRoute.substring(6);
    return rawRoute;
  }

  String _resultSemantics(AppLocalizations l10n, ProxyProbeResult r) {
    final route = _localizedRoute(l10n, r.route);
    return r.reachable
        ? l10n.settingsNetworkTestOk(r.label, r.elapsed.inMilliseconds, route)
        : l10n.settingsNetworkTestFail(r.label, route, r.error ?? '');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final coordinator = ref.watch(systemProxyCoordinatorProvider);
    final saved = ref.watch(networkProxySettingsProvider).asData?.value;
    if (saved != null && !_urlSeeded) {
      _urlSeeded = true;
      _urlController.text = saved.url;
    }
    final mode = saved?.mode ?? ProxyMode.system;
    final padding = EdgeInsets.symmetric(
      horizontal: kSettingsRowHorizontalPadding,
      vertical: t.space12,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.settingsNetworkProxyModeTitle,
                style: tt.titleMedium?.copyWith(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                  color: t.ink,
                ),
              ),
              SizedBox(height: t.space4),
              Text(
                l10n.settingsNetworkProxyModeHint,
                style: tt.bodySmall?.copyWith(color: t.ink2, height: 1.4),
              ),
              SizedBox(height: t.space12),
              EnjoySegmentedControl<ProxyMode>(
                expand: true,
                segments: [
                  EnjoySegment(
                    value: ProxyMode.system,
                    label: l10n.settingsNetworkProxyModeSystem,
                  ),
                  EnjoySegment(
                    value: ProxyMode.manual,
                    label: l10n.settingsNetworkProxyModeManual,
                  ),
                  EnjoySegment(
                    value: ProxyMode.direct,
                    label: l10n.settingsNetworkProxyModeDirect,
                  ),
                ],
                value: mode,
                onChanged: _selectMode,
              ),
              if (mode == ProxyMode.manual) ...[
                SizedBox(height: t.space12),
                TextField(
                  controller: _urlController,
                  decoration: InputDecoration(
                    labelText: l10n.settingsNetworkProxyUrlLabel,
                    hintText: l10n.settingsNetworkProxyUrlHint,
                    errorText: _showUrlError
                        ? l10n.settingsNetworkProxyUrlInvalid
                        : null,
                  ),
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  onSubmitted: (_) => _saveManual(l10n),
                ),
                SizedBox(height: t.space12),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: EnjoyButton.primary(
                    size: EnjoyButtonSize.small,
                    onPressed: () => _saveManual(l10n),
                    child: Text(l10n.settingsNetworkProxySave),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SettingsRowDivider(insetForLeading: false),
        ValueListenableBuilder<ResolvedProxy>(
          valueListenable: coordinator.resolved,
          builder: (context, resolved, _) {
            final label = _effectiveLabel(l10n, resolved);
            if (resolved.blocked) {
              return Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: kSettingsRowHorizontalPadding,
                  vertical: t.space12,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const EnjoyIconTile(
                      icon: EnjoyIcons.server,
                      size: kSettingsRowLeadingSize,
                    ),
                    const SizedBox(width: kSettingsRowLeadingGap),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            l10n.settingsNetworkEffectiveTitle,
                            style: tt.titleMedium?.copyWith(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w500,
                              letterSpacing: enjoyLetterSpacing(context, -0.15),
                              color: t.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            label,
                            style: tt.bodySmall?.copyWith(
                              color: t.danger,
                              height: 1.38,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }
            return SettingsRow(
              leadingIcon: EnjoyIcons.server,
              title: l10n.settingsNetworkEffectiveTitle,
              subtitle: label,
              enabled: true,
              showChevron: false,
            );
          },
        ),
        const SettingsRowDivider(insetForLeading: false),
        Padding(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: EnjoyButton.secondary(
                  size: EnjoyButtonSize.small,
                  onPressed: _testing ? null : () => _runTest(l10n),
                  child: _testing
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Builder(
                              builder: (ctx) => LoadingIcon(
                                size: 15,
                                strokeWidth: 2,
                                color: IconTheme.of(ctx).color ?? t.ink2,
                              ),
                            ),
                            SizedBox(width: t.space8),
                            Text(l10n.settingsNetworkTestRunning),
                          ],
                        )
                      : Text(l10n.settingsNetworkTestButton),
                ),
              ),
              if (_results.isNotEmpty) ...[
                SizedBox(height: t.space12),
                _ProbeResultsCard(
                  results: _results,
                  routeOf: (r) => _localizedRoute(l10n, r.route),
                  semanticsOf: (r) => _resultSemantics(l10n, r),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ProbeResultsCard extends StatelessWidget {
  const _ProbeResultsCard({
    required this.results,
    required this.routeOf,
    required this.semanticsOf,
  });

  final List<ProxyProbeResult> results;
  final String Function(ProxyProbeResult) routeOf;
  final String Function(ProxyProbeResult) semanticsOf;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: t.ground,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(t.radiusLg),
          side: BorderSide(color: t.line),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < results.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: t.line),
            NetworkProbeResultRow(
              result: results[i],
              route: routeOf(results[i]),
              semanticsLabel: semanticsOf(results[i]),
              tokens: t,
              textTheme: tt,
            ),
          ],
        ],
      ),
    );
  }
}

@visibleForTesting
class NetworkProbeResultRow extends StatelessWidget {
  const NetworkProbeResultRow({
    super.key,
    required this.result,
    required this.route,
    required this.semanticsLabel,
    required this.tokens,
    required this.textTheme,
  });

  final ProxyProbeResult result;
  final String route;
  final String semanticsLabel;
  final EnjoyThemeTokens tokens;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    final t = tokens;
    final isDirect = result.route == 'DIRECT';
    return Semantics(
      label: semanticsLabel,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: t.space12,
          vertical: t.space12 - 2,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  result.reachable
                      ? EnjoyIcons.checkCircleFill
                      : EnjoyIcons.errorFill,
                  size: 16,
                  color: result.reachable ? t.scoreGood : t.danger,
                ),
                SizedBox(width: t.space8),
                Expanded(
                  flex: 3,
                  child: Text(
                    result.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelLarge?.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: t.ink,
                    ),
                  ),
                ),
                SizedBox(width: t.space8),
                Flexible(
                  flex: 2,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 180),
                    child: Tooltip(
                      message: route,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: ShapeDecoration(
                          color: t.sunk,
                          shape: const StadiumBorder(),
                        ),
                        child: Text(
                          route,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: isDirect
                              ? textTheme.labelSmall?.copyWith(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  color: t.ink2,
                                )
                              : enjoyMonoStyle(
                                  context,
                                  size: 11.5,
                                  color: t.ink2,
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (result.reachable) ...[
                  SizedBox(width: t.space8),
                  Text(
                    '${result.elapsed.inMilliseconds} ms',
                    style: enjoyMonoStyle(
                      context,
                      size: 12,
                      weight: FontWeight.w600,
                      color: t.ink2,
                    ),
                  ),
                ],
              ],
            ),
            if (!result.reachable &&
                result.error != null &&
                result.error!.isNotEmpty) ...[
              SizedBox(height: t.space4),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 24),
                child: Text(
                  result.error!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    fontSize: 12,
                    color: t.danger,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
