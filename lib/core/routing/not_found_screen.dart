/// Fallback screen for unknown go_router locations.
library;

import 'dart:math' as math;

import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_logo.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

const String _kUriSentinel = '\u0000';

String _sanitizedPath(Uri uri) {
  final raw = uri.path.trim();
  if (raw.isEmpty || raw == '/') return '';
  return raw.startsWith('/') ? raw : '/$raw';
}

class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({required this.uri, super.key});

  final Uri uri;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final tt = Theme.of(context).textTheme;
    final router = GoRouter.maybeOf(context);
    final canPop = router?.canPop() ?? Navigator.canPop(context);
    final path = _sanitizedPath(uri);

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, viewport) {
            final narrow = viewport.maxWidth < t.breakpointCompact;
            final pad = narrow ? t.space24 : t.space32;
            final maxPillWidth = math.max(
              140.0,
              math.min(280.0, viewport.maxWidth - pad * 2 - 24),
            );
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: viewport.maxHeight),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Padding(
                      padding: EdgeInsets.all(pad),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ExcludeSemantics(
                            child: RotatedBox(
                              quarterTurns: 2,
                              child: EnjoyLogoMark(
                                size: narrow ? 96 : 132,
                                opacity: 0.55,
                              ),
                            ),
                          ),
                          SizedBox(height: t.space20),
                          Text(
                            l10n.notFoundTitle,
                            textAlign: TextAlign.center,
                            style: enjoyDisplayStyle(
                              context,
                              size: narrow ? 32 : 40,
                              height: 1.12,
                              letterSpacing: narrow ? -0.64 : -0.8,
                              color: tt.displaySmall?.color,
                            ),
                          ),
                          SizedBox(height: t.space12 - 2),
                          _NotFoundSubtitle(
                            l10n: l10n,
                            path: path,
                            maxPillWidth: maxPillWidth,
                          ),
                          SizedBox(height: t.space24),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: t.space12,
                            runSpacing: t.space12,
                            children: [
                              if (canPop)
                                EnjoyButton.secondary(
                                  icon: EnjoyIcons.backDirectional,
                                  onPressed: () {
                                    if (router != null && router.canPop()) {
                                      router.pop();
                                    } else {
                                      Navigator.maybePop(context);
                                    }
                                  },
                                  child: Text(
                                    MaterialLocalizations.of(context)
                                        .backButtonTooltip,
                                  ),
                                ),
                              EnjoyButton.brand(
                                onPressed: () => context.go(AppRoutes.home),
                                child: Text(l10n.notFoundBackHome),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _NotFoundSubtitle extends StatelessWidget {
  const _NotFoundSubtitle({
    required this.l10n,
    required this.path,
    required this.maxPillWidth,
  });

  final AppLocalizations l10n;
  final String path;
  final double maxPillWidth;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final baseStyle = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(fontSize: 15, height: 1.6, color: t.ink2);

    if (path.isEmpty) {
      return Text(
        l10n.notFoundSubtitle('/'),
        textAlign: TextAlign.center,
        style: baseStyle,
      );
    }

    final template = l10n.notFoundSubtitle(_kUriSentinel);
    final parts = template.split(_kUriSentinel);
    if (parts.length != 2) {
      return Text(
        l10n.notFoundSubtitle(path),
        textAlign: TextAlign.center,
        style: baseStyle,
      );
    }

    return Text.rich(
      TextSpan(
        style: baseStyle,
        children: [
          if (parts[0].isNotEmpty) TextSpan(text: parts[0]),
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxPillWidth),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: ShapeDecoration(
                  color: t.sunk,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(t.radiusSm),
                    side: BorderSide(color: t.line),
                  ),
                ),
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    path,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: enjoyMonoStyle(context, size: 12.5, color: t.ink2),
                  ),
                ),
              ),
            ),
          ),
          if (parts[1].isNotEmpty) TextSpan(text: parts[1]),
        ],
      ),
      textAlign: TextAlign.center,
    );
  }
}
