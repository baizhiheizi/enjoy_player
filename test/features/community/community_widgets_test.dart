import 'dart:async';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/features/community/application/active_users_provider.dart';
import 'package:enjoy_player/features/community/domain/active_user.dart';
import 'package:enjoy_player/features/community/presentation/community_activity_avatars.dart';
import 'package:enjoy_player/features/community/presentation/community_activity_card.dart';
import 'package:enjoy_player/features/community/presentation/community_activity_metrics.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('ActiveUser.fromJson', () {
    test('reads id/name and rasterizes DiceBear svg URLs', () {
      final u = ActiveUser.fromJson(const {
        'id': 42,
        'name': 'Alice',
        'avatarUrl': 'https://api.dicebear.com/9.x/seed/svg',
      });
      expect(u.id, '42');
      expect(u.name, 'Alice');
      expect(u.avatarUrl, 'https://api.dicebear.com/9.x/seed/png');
    });

    test('preserves non-DiceBear URLs unchanged', () {
      final u = ActiveUser.fromJson(const {
        'id': 'u',
        'name': 'Bob',
        'avatarUrl': 'https://cdn.example.com/p.png',
      });
      expect(u.avatarUrl, 'https://cdn.example.com/p.png');
    });

    test('handles null avatarUrl', () {
      final u = ActiveUser.fromJson(const {'id': 'u', 'name': 'Bob'});
      expect(u.avatarUrl, isNull);
    });
  });

  group('ActiveUsersResponse.fromJson', () {
    test('parses empty users list', () {
      final r = ActiveUsersResponse.fromJson(const {
        'users': <Object?>[],
        'count': 0,
      });
      expect(r.users, isEmpty);
      expect(r.count, 0);
      expect(r.recordingsCountToday, isNull);
      expect(r.recordingsDurationToday, isNull);
    });

    test('falls back to users.length when count is missing', () {
      final r = ActiveUsersResponse.fromJson(const {
        'users': [
          {'id': '1', 'name': 'a'},
          {'id': '2', 'name': 'b'},
        ],
      });
      expect(r.count, 2);
    });

    test('parses today stats as nullable ints', () {
      final r = ActiveUsersResponse.fromJson(const {
        'users': <Object?>[],
        'count': 5,
        'recordingsCountToday': 7,
        'recordingsDurationToday': 1830000,
      });
      expect(r.recordingsCountToday, 7);
      expect(r.recordingsDurationToday, 1830000);
    });

    test('skips malformed user entries', () {
      final r = ActiveUsersResponse.fromJson(<String, dynamic>{
        'users': [
          {'id': '1', 'name': 'ok'},
          'not-a-map',
          null,
          {'id': '2', 'name': 'also-ok'},
        ],
        'count': 9,
      });
      expect(r.users.map((u) => u.id), ['1', '2']);
      expect(r.count, 9);
    });
  });

  group('community widgets', () {
    Widget localized(Widget Function(BuildContext) build) {
      return MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(builder: build),
      );
    }

    testWidgets(
      'OverlappingAvatarStack paints +extra chip when over capacity',
      (tester) async {
        final users = List.generate(
          12,
          (i) => ActiveUser(id: '$i', name: 'U$i'),
        );
        await tester.pumpWidget(
          localized(
            (ctx) => Scaffold(
              body: SizedBox(
                width: 200,
                child: OverlappingAvatarStack(
                  users: users,
                  totalCount: 12,
                  maxShown: 4,
                  cs: Theme.of(ctx).colorScheme,
                ),
              ),
            ),
          ),
        );
        expect(find.text('+8'), findsOneWidget);
      },
    );

    testWidgets('InlineMetric renders its value and label', (tester) async {
      await tester.pumpWidget(
        localized(
          (ctx) => Scaffold(
            body: InlineMetric(
              value: '5',
              label: 'rec',
              cs: Theme.of(ctx).colorScheme,
              tabular: const [],
            ),
          ),
        ),
      );
      expect(find.text('5'), findsOneWidget);
      expect(find.text('rec'), findsOneWidget);
    });

    testWidgets(
      'OverlappingAvatarStack caps overflow badge at +99 and uses FontWeight.w600',
      (tester) async {
        final users = List.generate(
          6,
          (i) => ActiveUser(id: '$i', name: 'U$i'),
        );
        await tester.pumpWidget(
          localized(
            (ctx) => Scaffold(
              body: OverlappingAvatarStack(
                users: users,
                totalCount: 350,
                maxShown: 4,
                cs: Theme.of(ctx).colorScheme,
              ),
            ),
          ),
        );
        expect(find.text('+99'), findsOneWidget);
        final badgeText = tester.widget<Text>(find.text('+99'));
        expect(badgeText.style?.fontWeight, FontWeight.w600);
        final foregroundRings = tester.widgetList<DecoratedBox>(
          find.byWidgetPredicate(
            (w) =>
                w is DecoratedBox &&
                w.position == DecorationPosition.foreground &&
                w.decoration is BoxDecoration &&
                (w.decoration as BoxDecoration).shape == BoxShape.circle,
          ),
        );
        expect(foregroundRings, hasLength(5));
      },
    );

    testWidgets(
      'CommunityActivityCard uses shimmer loading and EnjoyButton.ghost on error',
      (tester) async {
        final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
        final completer = Completer<ActiveUsersResponse?>();

        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey<String>('community-loading-scope'),
            overrides: [
              activeUsersProvider.overrideWith((ref) => completer.future),
            ],
            child: MaterialApp(
              theme: ThemeData(
                colorScheme: scheme,
                extensions: [EnjoyThemeTokens.build(scheme)],
              ),
              localizationsDelegates: appLocalizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const Scaffold(
                body: SizedBox(width: 300, child: CommunityActivityCard()),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));

        expect(tester.takeException(), isNull);
        expect(find.byType(SkeletonTickerHost), findsOneWidget);
        expect(find.byType(Skeleton), findsWidgets);
        final loadingRings = tester.widgetList<DecoratedBox>(
          find.byWidgetPredicate(
            (w) =>
                w is DecoratedBox &&
                w.position == DecorationPosition.foreground &&
                w.decoration is BoxDecoration &&
                (w.decoration as BoxDecoration).shape == BoxShape.circle,
          ),
        );
        expect(loadingRings, hasLength(3));

        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey<String>('community-error-scope'),
            overrides: [
              activeUsersProvider.overrideWith(
                (ref) async => throw StateError('offline'),
              ),
            ],
            child: MaterialApp(
              theme: ThemeData(
                colorScheme: scheme,
                extensions: [EnjoyThemeTokens.build(scheme)],
              ),
              localizationsDelegates: appLocalizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const Scaffold(
                body: SizedBox(width: 300, child: CommunityActivityCard()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final retryButton = tester.widget<EnjoyButton>(
          find.byType(EnjoyButton),
        );
        expect(retryButton.variant, EnjoyButtonVariant.ghost);
        expect(retryButton.size, EnjoyButtonSize.small);
      },
    );
  });
}
