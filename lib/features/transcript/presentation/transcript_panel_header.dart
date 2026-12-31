/// Bottom fade scrim host for [TranscriptPanel].
library;

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:material_ui/material_ui.dart';

class TranscriptBottomFadeScrimHost extends StatelessWidget {
  const TranscriptBottomFadeScrimHost({
    required this.child,
    this.showScrim = true,
    super.key,
  });

  final Widget child;
  final bool showScrim;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final dockInset = MediaQuery.paddingOf(context).bottom;
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        if (showScrim)
          Positioned(
            left: 0,
            right: 0,
            bottom: dockInset,
            height: 28,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [t.ground.withValues(alpha: 0), t.ground],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
