/// Duet-themed pull-to-refresh wrapper.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';

class EnjoyRefreshIndicator extends StatelessWidget {
  const EnjoyRefreshIndicator({
    super.key,
    required this.onRefresh,
    required this.child,
    this.notificationPredicate = defaultScrollNotificationPredicate,
  });

  final Future<void> Function() onRefresh;
  final Widget child;
  final ScrollNotificationPredicate notificationPredicate;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return RefreshIndicator(
      onRefresh: onRefresh,
      notificationPredicate: notificationPredicate,
      backgroundColor: t.raised,
      color: t.ink,
      strokeWidth: 2,
      elevation: 1,
      child: child,
    );
  }
}
