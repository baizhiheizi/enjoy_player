import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_avatar.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/library/domain/learning_statistics.dart';
import 'package:enjoy_player/features/subscription/application/current_tier_provider.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:enjoy_player/shell/profile/profile_hero_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../fakes/fakes.dart';

const _profile = UserProfile(
  id: '24000001',
  email: 'reader@example.com',
  name: 'Reader',
);

Widget _themed({required List<Override> overrides, required Widget child}) {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      theme: ThemeData(
        colorScheme: scheme,
        useMaterial3: true,
        extensions: [EnjoyThemeTokens.build(scheme)],
      ),
      locale: const Locale('en', 'US'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shows Enjoy ID instead of email on secondary line', (
    tester,
  ) async {
    await tester.pumpWidget(
      _themed(
        overrides: [
          authCtrlProvider.overrideWith(
            () => FakeAuthCtrl.signedIn(profile: _profile),
          ),
        ],
        child: const ProfileHeroCard(profile: _profile),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('2400 0001'), findsOneWidget);
    expect(find.text('reader@example.com'), findsNothing);
    expect(find.text('Reader'), findsOneWidget);
    expect(find.text('Edit profile'), findsOneWidget);
  });

  testWidgets('tier badge hugs the name row instead of stretching', (
    tester,
  ) async {
    await tester.pumpWidget(
      _themed(
        overrides: [
          authCtrlProvider.overrideWith(
            () => FakeAuthCtrl.signedIn(profile: _profile),
          ),
        ],
        child: const ProfileHeroCard(profile: _profile),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Free'), findsOneWidget);
    final badge = find
        .ancestor(of: find.text('Free'), matching: find.byType(Container))
        .first;
    expect(tester.getSize(badge).width, lessThan(120));
  });

  testWidgets('pro tier swaps the badge tint and drops the upgrade button', (
    tester,
  ) async {
    await tester.pumpWidget(
      _themed(
        overrides: [
          authCtrlProvider.overrideWith(
            () => FakeAuthCtrl.signedIn(profile: _profile),
          ),
          currentTierProvider.overrideWithValue(SubscriptionTier.pro),
        ],
        child: const ProfileHeroCard(profile: _profile),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pro'), findsOneWidget);
    expect(find.text('Upgrade to Pro'), findsNothing);
  });

  testWidgets(
    'credits card tints used count danger at 90% without duplicate upgrade CTA and keeps permanent credits visible',
    (tester) async {
      final l10n = lookupAppLocalizations(const Locale('en'));
      await tester.pumpWidget(
        _themed(
          overrides: const [],
          child: const ProfileCreditsCard(
            used: 950,
            limit: 1000,
            permanent: 2400,
            tier: SubscriptionTier.free,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final ctx = tester.element(find.byType(ProfileCreditsCard));
      final tokens = EnjoyThemeTokens.of(ctx);
      expect(
        find.text(l10n.profileCreditsLowWithPermanent('2,400')),
        findsOneWidget,
      );
      expect(find.text(l10n.subscriptionUpgradeShort), findsNothing);
      expect(find.text(l10n.profileCreditsUsageLink), findsOneWidget);

      final figure = tester.widget<Text>(
        find.byKey(const ValueKey<String>('profile-credits-figure')),
      );
      final usedSpan =
          (figure.textSpan! as TextSpan).children!.first as TextSpan;
      expect(usedSpan.style?.color, tokens.danger);

      final bar = tester.widget<DecoratedBox>(
        find.byKey(const ValueKey<String>('profile-credits-bar-fill')),
      );
      expect((bar.decoration as BoxDecoration).gradient, isNotNull);
    },
  );

  testWidgets('credits card stays neutral below the low threshold', (
    tester,
  ) async {
    final l10n = lookupAppLocalizations(const Locale('en'));
    await tester.pumpWidget(
      _themed(
        overrides: const [],
        child: const ProfileCreditsCard(
          used: 640,
          limit: 1000,
          permanent: 2400,
          tier: SubscriptionTier.free,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(l10n.profileCreditsRunningLow), findsNothing);
    expect(find.text(l10n.subscriptionUpgradeShort), findsNothing);
    expect(
      find.text(l10n.profileCreditsResetsWithPermanent('2,400')),
      findsOneWidget,
    );
  });

  testWidgets('practice card hints while every stat is zero', (tester) async {
    final l10n = lookupAppLocalizations(const Locale('en'));
    await tester.pumpWidget(
      _themed(
        overrides: const [],
        child: ProfilePracticeCard(stats: LearningStatistics.empty()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(l10n.profilePracticeEmptyHint), findsOneWidget);
  });

  testWidgets('practice card omits the hint once a stat is nonzero', (
    tester,
  ) async {
    final l10n = lookupAppLocalizations(const Locale('en'));
    await tester.pumpWidget(
      _themed(
        overrides: const [],
        child: const ProfilePracticeCard(
          stats: LearningStatistics(
            today: PeriodStats(recordingDurationMs: 60000, recordingCount: 1),
            week: PeriodStats(recordingDurationMs: 60000, recordingCount: 1),
            month: PeriodStats(recordingDurationMs: 60000, recordingCount: 1),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(l10n.profilePracticeEmptyHint), findsNothing);
  });

  test('formatEnjoyId groups numeric ids and leaves others alone', () {
    expect(formatEnjoyId('10482231'), '1048 2231');
    expect(formatEnjoyId('42'), '42');
    expect(formatEnjoyId('u1_x'), 'u1_x');
  });

  testWidgets('phone-width hero puts the avatar beside the name', (
    tester,
  ) async {
    await tester.pumpWidget(
      _themed(
        overrides: [
          authCtrlProvider.overrideWith(
            () => FakeAuthCtrl.signedIn(profile: _profile),
          ),
        ],
        child: const Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: 390,
            child: ProfileHeroCard(profile: _profile),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final avatar = tester.getRect(find.byType(EnjoyAvatar));
    final name = tester.getRect(find.text('Reader'));
    expect(name.left, greaterThan(avatar.right));
    expect(name.top, lessThan(avatar.bottom));
    expect(avatar.width, lessThan(64));

    final edit = tester.getSize(
      find.ancestor(
        of: find.text('Edit profile'),
        matching: find.byType(EnjoyButton),
      ),
    );
    final upgrade = tester.getSize(
      find.ancestor(
        of: find.text('Upgrade to Pro'),
        matching: find.byType(EnjoyButton),
      ),
    );
    expect(edit.width, moreOrLessEquals(upgrade.width, epsilon: 0.5));
    expect(tester.getSize(find.byType(ProfileHeroCard)).height, lessThan(200));

    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(find.byTooltip(l10n.profileCopyId), findsOneWidget);
    expect(find.byTooltip(l10n.profileCopied), findsNothing);
    final copyTarget = tester.getSize(
      find.byKey(const ValueKey<String>('profile-copy-enjoy-id')),
    );
    expect(copyTarget.height, greaterThanOrEqualTo(44));
  });

  testWidgets('practice figures scale to fit instead of truncating', (
    tester,
  ) async {
    await tester.pumpWidget(
      _themed(
        overrides: const [],
        child: const Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: 340,
            child: ProfilePracticeCard(
              stats: LearningStatistics(
                today: PeriodStats(
                  recordingDurationMs: 720000,
                  recordingCount: 1,
                ),
                week: PeriodStats(
                  recordingDurationMs: 6480000,
                  recordingCount: 1,
                ),
                month: PeriodStats(
                  recordingDurationMs: 21720000,
                  recordingCount: 1,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final figure in ['1h 48m', '6h 02m']) {
      final text = tester.widget<Text>(find.text(figure));
      expect(text.overflow, isNot(TextOverflow.ellipsis));
      expect(
        find.ancestor(of: find.text(figure), matching: find.byType(FittedBox)),
        findsOneWidget,
      );
    }
    final labels = [
      'Today',
      'This week',
      'This month',
    ].map((label) => tester.getTopLeft(find.text(label)).dy).toSet();
    expect(labels, hasLength(1));
  });

  testWidgets('practice card localizes hour and minute units in zh', (
    tester,
  ) async {
    final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('zh'),
          theme: ThemeData(
            colorScheme: scheme,
            extensions: [EnjoyThemeTokens.build(scheme)],
          ),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(
            body: ProfilePracticeCard(
              stats: LearningStatistics(
                today: PeriodStats(
                  recordingDurationMs: 720000,
                  recordingCount: 1,
                ),
                week: PeriodStats(
                  recordingDurationMs: 6480000,
                  recordingCount: 1,
                ),
                month: PeriodStats(
                  recordingDurationMs: 21720000,
                  recordingCount: 1,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1小时 48分'), findsOneWidget);
    expect(find.text('6小时 02分'), findsOneWidget);
  });
}
