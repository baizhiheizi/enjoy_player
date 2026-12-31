/// Compact push-route app bar — back chevron + title + optional actions.
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:material_ui/material_ui.dart';

/// Shared chrome for secondary routes (replaces ad-hoc [AppBar] / custom back rows).
class EnjoySubpageAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  const EnjoySubpageAppBar({
    super.key,
    required this.title,
    this.actions,
    this.leading,
    this.onBack,
    this.automaticallyImplyLeading = true,
  });

  final String title;
  final List<Widget>? actions;
  final Widget? leading;

  /// When set, replaces the default back affordance.
  final VoidCallback? onBack;
  final bool automaticallyImplyLeading;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final canPop = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;

    final effectiveLeading =
        leading ??
        (onBack != null || (automaticallyImplyLeading && canPop)
            ? EnjoyBackButton(
                onPressed: onBack ?? () => Navigator.maybePop(context),
              )
            : null);

    return Material(
      color: t.paper,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: t.line)),
        ),
        child: AppBar(
          automaticallyImplyLeading: false,
          leading: effectiveLeading,
          leadingWidth: effectiveLeading == null ? 0 : 56,
          toolbarHeight: 64,
          backgroundColor: Colors.transparent,
          title: Semantics(
            header: true,
            child: Text(
              title,
              style: tt.titleMedium?.copyWith(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                letterSpacing: enjoyLetterSpacing(context, -0.25),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          actions: [
            ...?actions,
            SizedBox(width: t.space8),
          ],
          centerTitle: false,
          titleSpacing: effectiveLeading == null ? t.space20 : t.space4,
        ),
      ),
    );
  }
}

/// Quiet chevron back control used by subpage chrome and floating player UI.
class EnjoyBackButton extends StatelessWidget {
  const EnjoyBackButton({super.key, required this.onPressed, this.icon});

  final VoidCallback onPressed;

  /// Defaults to a left chevron.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final cs = Theme.of(context).colorScheme;
    final tooltip = MaterialLocalizations.of(context).backButtonTooltip;
    return Center(
      child: Tooltip(
        message: tooltip,
        child: EnjoyPressable(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(t.radiusControl),
          pressedScale: 0.93,
          semanticsLabel: tooltip,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: SizedBox(
                width: 36,
                height: 36,
                child: Center(
                  child: Icon(
                    icon ?? EnjoyIcons.backDirectional,
                    size: 20,
                    color: cs.onSurface,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
