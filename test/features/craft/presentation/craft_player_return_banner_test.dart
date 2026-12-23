import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/craft/domain/craft_route.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_player_return_banner.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'CraftPlayerReturnBanner renders borrowed line and invokes callbacks',
    (tester) async {
      var returned = false;
      String? usedQuote;
      final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            colorScheme: scheme,
            extensions: [EnjoyThemeTokens.build(scheme)],
          ),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: CraftPlayerReturnBanner(
              returnContext: const CraftReturnContext(
                mediaId: 'm1',
                positionSec: 10.5,
                lineIndex: 1,
                quoteText: "I'm running a bit behind, so let's keep it quick.",
              ),
              onReturnToPlayer: () => returned = true,
              onUseQuote: (quote) => usedQuote = quote,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('From player · Line 2'), findsOneWidget);
      expect(
        find.text('“I\'m running a bit behind, so let\'s keep it quick.”'),
        findsOneWidget,
      );

      await tester.tap(find.text('Use this line'));
      expect(usedQuote, "I'm running a bit behind, so let's keep it quick.");

      await tester.tap(find.text('Back to player'));
      expect(returned, isTrue);
    },
  );
}
