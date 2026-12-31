/// Density tokens for the transcript list and echo region controls.
library;

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:flutter/widgets.dart';

/// Density values as a record — structural `==` / `hashCode` for free.
typedef TranscriptDensity = ({
  double listHorizontalPadding,
  double listVerticalPadding,
  double lineInterGap,
  double echoBottomPanelGap,
});

/// Returns compact values below [EnjoyThemeTokens.breakpointCompact],
/// full-spacing otherwise.
TranscriptDensity transcriptDensityOf(BuildContext context) {
  final tok = EnjoyThemeTokens.of(context);
  final compact = MediaQuery.sizeOf(context).width < tok.breakpointCompact;
  return (
    listHorizontalPadding: compact ? tok.space16 : tok.space12,
    listVerticalPadding: compact ? tok.space4 : tok.space8,
    lineInterGap: compact ? 2 : tok.space4,
    echoBottomPanelGap: compact ? tok.space4 : tok.space8,
  );
}
