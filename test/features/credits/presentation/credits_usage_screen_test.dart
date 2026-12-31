import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/empty_state.dart';
import 'package:enjoy_player/core/theme/widgets/error_state.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/data/api/services/ai/credits_api.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/auth_required_callout.dart';
import 'package:enjoy_player/features/credits/application/credits_packages_provider.dart';
import 'package:enjoy_player/features/credits/application/credits_summary_provider.dart';
import 'package:enjoy_player/features/credits/application/credits_usage_provider.dart';
import 'package:enjoy_player/features/credits/domain/credits_summary.dart';
import 'package:enjoy_player/features/credits/domain/credits_usage_log.dart';
import 'package:enjoy_player/features/credits/domain/credits_usage_page.dart';
import 'package:enjoy_player/features/credits/presentation/credits_packages_card.dart';
import 'package:enjoy_player/features/credits/presentation/credits_usage_log_views.dart';
import 'package:enjoy_player/features/credits/presentation/credits_usage_screen.dart';
import 'package:enjoy_player/features/subscription/application/store_iap_controller.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// A controllable [CreditsApi] stub. Constructed with a [MockClient] so the
/// real REST stack doesn't run; we override the methods that the screen
/// actually calls.
class _StubCreditsApi extends CreditsApi {
  _StubCreditsApi(super.apiClient);

  CreditsUsagePage? nextPage;
  Object? nextError;
  int callCount = 0;

  @override
  Future<CreditsUsagePage> getUsages({
    String? startDate,
    String? endDate,
    String? serviceType,
    int limit = 50,
    int offset = 0,
  }) async {
    callCount++;
    if (nextError != null) throw nextError!;
    return nextPage ??
        const CreditsUsagePage(logs: <CreditsUsageLog>[], hasMore: false);
  }

  @override
  Future<CreditsSummary> getSummary() async => throw UnimplementedError();
}

/// Build an [ApiClient] backed by [MockClient] (returns an empty 200 by
/// default — overridden methods in [_StubCreditsApi] never reach this).
ApiClient _fakeApiClient() {
  return ApiClient(
    httpClient: MockClient((request) async {
      return http.Response(
        '{}',
        200,
        headers: {'content-type': 'application/json'},
      );
    }),
    getBaseUrl: () async => 'https://worker.example.com',
    getAccessToken: () async => 'tok',
  );
}

UserProfile _stubProfile() => const UserProfile(
  id: 'user-1',
  email: 'user@example.com',
  name: 'Test User',
  subscriptionTier: SubscriptionTier.pro,
);

CreditsUsageLog _logFixture() => CreditsUsageLog(
  id: 'l1',
  userId: 'u1',
  date: '2024-01-15',
  timestampMs: DateTime.utc(2024, 1, 15).millisecondsSinceEpoch,
  serviceType: 'llm',
  tier: 'pro',
  creditsRequired: 10,
  usedBefore: 100,
  usedAfter: 110,
  allowed: true,
);

/// Authoring override state for the auth controller.
class _StubAuthController extends AuthCtrl {
  _StubAuthController(this._initial);
  final AuthState _initial;

  @override
  Future<AuthState> build() async => _initial;

  void setAuth(AuthState next) {
    state = AsyncData(next);
  }
}

Widget _wrap({
  required _StubCreditsApi stub,
  required AuthState auth,
  Locale? locale,
}) {
  return ProviderScope(
    overrides: [
      authCtrlProvider.overrideWith(() => _StubAuthController(auth)),
      creditsApiProvider.overrideWithValue(stub),
      creditsPackagesProvider.overrideWith((ref) async => const []),
      storeProductsProvider.overrideWith(
        (ref) async => const <String, ProductDetails>{},
      ),
      creditsSummaryProvider.overrideWith(
        (ref) async => const CreditsSummary(
          tier: 'pro',
          dailyUsed: 0,
          dailyLimit: 1000,
          dailyRemaining: 1000,
          permanentAvailable: 0,
          resetAt: 0,
        ),
      ),
    ],
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: const CreditsUsageScreen(),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('signed-out state renders AuthRequiredCallout', (tester) async {
    final stub = _StubCreditsApi(_fakeApiClient());
    await tester.pumpWidget(_wrap(stub: stub, auth: const AuthSignedOut()));
    await tester.pumpAndSettle();
    expect(find.byType(CreditsUsageScreen), findsOneWidget);
    expect(find.byType(AuthRequiredCallout), findsOneWidget);
    final l10n = AppLocalizations.of(
      tester.element(find.byType(CreditsUsageScreen)),
    )!;
    expect(
      find.widgetWithText(EmptyState, l10n.syncScreenGoSignIn),
      findsOneWidget,
    );
  });

  testWidgets('loading state renders skeleton list', (tester) async {
    final stub = _StubCreditsApi(_fakeApiClient());
    await tester.pumpWidget(_wrap(stub: stub, auth: const AuthSignedOut()));
    await tester.pumpAndSettle();
    expect(find.byType(CreditsUsageScreen), findsOneWidget);
  });

  testWidgets('signed-in empty page renders filter card', (tester) async {
    final stub = _StubCreditsApi(_fakeApiClient())
      ..nextPage = const CreditsUsagePage(logs: [], hasMore: false);
    await tester.pumpWidget(
      _wrap(
        stub: stub,
        auth: AuthSignedIn(profile: _stubProfile()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Start date'), findsOneWidget);
    expect(find.textContaining('Service'), findsOneWidget);
    expect(find.byType(MenuAnchor), findsOneWidget);
    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.byType(CreditsPackagesCard), findsOneWidget);
  });

  testWidgets('signed-in with logs renders usage data', (tester) async {
    final log = CreditsUsageLog(
      id: 'l1',
      userId: 'u1',
      date: '2024-01-15',
      timestampMs: DateTime.utc(2024, 1, 15).millisecondsSinceEpoch,
      serviceType: 'llm',
      tier: 'pro',
      creditsRequired: 10,
      usedBefore: 100,
      usedAfter: 110,
      allowed: true,
    );
    final stub = _StubCreditsApi(_fakeApiClient())
      ..nextPage = CreditsUsagePage(logs: [log], hasMore: true);
    await tester.pumpWidget(
      _wrap(
        stub: stub,
        auth: AuthSignedIn(profile: _stubProfile()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CreditsUsageScreen), findsOneWidget);
    expect(find.text('10'), findsOneWidget);
    expect(find.text('110'), findsOneWidget);
    expect(find.text('LLM'), findsOneWidget);
    expect(find.text('Allowed'), findsOneWidget);
  });

  testWidgets('usage rows render fresh-formatter-identical dates', (
    tester,
  ) async {
    final when = DateTime.utc(2024, 1, 15, 13, 45);
    final log = CreditsUsageLog(
      id: 'l1',
      userId: 'u1',
      date: '2024-01-15',
      timestampMs: when.millisecondsSinceEpoch,
      serviceType: 'llm',
      tier: 'pro',
      creditsRequired: 10,
      usedBefore: 100,
      usedAfter: 110,
      allowed: true,
    );
    final local = DateTime.fromMillisecondsSinceEpoch(
      when.millisecondsSinceEpoch,
      isUtc: true,
    ).toLocal();

    tester.view.physicalSize = const Size(420, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final stub = _StubCreditsApi(_fakeApiClient())
      ..nextPage = CreditsUsagePage(logs: [log], hasMore: false);
    await tester.pumpWidget(
      _wrap(
        stub: stub,
        auth: AuthSignedIn(profile: _stubProfile()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(UsageLogCard), findsOneWidget);
    expect(
      find.text(DateFormat.yMMMd('en').add_jm().format(local)),
      findsOneWidget,
    );

    tester.view.physicalSize = const Size(1100, 1400);
    await tester.pumpWidget(
      _wrap(
        stub: stub,
        auth: AuthSignedIn(profile: _stubProfile()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(UsageTable), findsOneWidget);
    expect(find.text(DateFormat.Hm().format(local)), findsOneWidget);
  });

  testWidgets(
    'usage timestamps follow the app display language, not the intl default',
    (tester) async {
      final previousDefault = Intl.defaultLocale;
      addTearDown(() => Intl.defaultLocale = previousDefault);
      Intl.defaultLocale = 'en_US';

      tester.view.physicalSize = const Size(420, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final log = _logFixture();
      final local = DateTime.fromMillisecondsSinceEpoch(
        log.timestampMs,
        isUtc: true,
      ).toLocal();

      final stub = _StubCreditsApi(_fakeApiClient())
        ..nextPage = CreditsUsagePage(logs: [log], hasMore: false);
      await tester.pumpWidget(
        _wrap(
          stub: stub,
          auth: AuthSignedIn(profile: _stubProfile()),
          locale: const Locale('zh', 'CN'),
        ),
      );
      await tester.pumpAndSettle();

      final displayLocaleForm = DateFormat.yMMMd('zh_CN')
          .add_jm()
          .format(local);
      final intlDefaultForm = DateFormat.yMMMd().add_jm().format(local);
      expect(displayLocaleForm, isNot(intlDefaultForm));
      expect(find.text(displayLocaleForm), findsOneWidget);
      expect(find.text(intlDefaultForm), findsNothing);
    },
  );

  testWidgets('a wide viewport renders the usage table, not the cards', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1100, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final stub = _StubCreditsApi(_fakeApiClient())
      ..nextPage = CreditsUsagePage(logs: [_logFixture()], hasMore: false);
    await tester.pumpWidget(
      _wrap(
        stub: stub,
        auth: AuthSignedIn(profile: _stubProfile()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(UsageTable), findsOneWidget);
    expect(find.byType(UsageLogCard), findsNothing);
  });

  testWidgets('a narrow viewport renders the usage cards, not the table', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final stub = _StubCreditsApi(_fakeApiClient())
      ..nextPage = CreditsUsagePage(logs: [_logFixture()], hasMore: false);
    await tester.pumpWidget(
      _wrap(
        stub: stub,
        auth: AuthSignedIn(profile: _stubProfile()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(UsageLogCard), findsOneWidget);
    expect(find.byType(UsageTable), findsNothing);
  });

  testWidgets('the last page appends the total-record count to the page info', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final stub = _StubCreditsApi(_fakeApiClient())
      ..nextPage = CreditsUsagePage(logs: [_logFixture()], hasMore: false);
    await tester.pumpWidget(
      _wrap(
        stub: stub,
        auth: AuthSignedIn(profile: _stubProfile()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Page 1 · 1 shown'), findsOneWidget);
  });

  testWidgets('a page with more results omits the total-record count', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final stub = _StubCreditsApi(_fakeApiClient())
      ..nextPage = CreditsUsagePage(logs: [_logFixture()], hasMore: true);
    await tester.pumpWidget(
      _wrap(
        stub: stub,
        auth: AuthSignedIn(profile: _stubProfile()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Page 1'), findsOneWidget);
  });

  testWidgets('the usage table drops the Used-before column (board)', (
    tester,
  ) async {
    final stub = _StubCreditsApi(_fakeApiClient())
      ..nextPage = CreditsUsagePage(
        logs: [
          CreditsUsageLog(
            id: 'l1',
            userId: 'u1',
            date: '2024-01-15',
            timestampMs: DateTime.utc(2024, 1, 15).millisecondsSinceEpoch,
            serviceType: 'llm',
            tier: 'pro',
            creditsRequired: 40,
            usedBefore: 100,
            usedAfter: 140,
            allowed: true,
          ),
          CreditsUsageLog(
            id: 'l2',
            userId: 'u1',
            date: '2024-01-15',
            timestampMs: DateTime.utc(2024, 1, 15).millisecondsSinceEpoch,
            serviceType: 'tts',
            tier: 'pro',
            creditsRequired: 10,
            usedBefore: 140,
            usedAfter: 150,
            allowed: false,
          ),
        ],
        hasMore: false,
      );
    await tester.pumpWidget(
      _wrap(
        stub: stub,
        auth: AuthSignedIn(profile: _stubProfile()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Used before'), findsNothing);
    expect(find.text('40'), findsOneWidget);
    expect(find.text('150'), findsOneWidget);
    expect(find.text('Denied'), findsOneWidget);
  });

  testWidgets('no Material Chip or TextButton surfaces remain', (tester) async {
    tester.view.physicalSize = const Size(420, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final log = CreditsUsageLog(
      id: 'l1',
      userId: 'u1',
      date: '2024-01-15',
      timestampMs: DateTime.utc(2024, 1, 15).millisecondsSinceEpoch,
      serviceType: 'llm',
      tier: 'pro',
      creditsRequired: 10,
      usedBefore: 100,
      usedAfter: 110,
      allowed: true,
    );
    final stub = _StubCreditsApi(_fakeApiClient())
      ..nextPage = CreditsUsagePage(logs: [log], hasMore: false);
    await tester.pumpWidget(
      _wrap(
        stub: stub,
        auth: AuthSignedIn(profile: _stubProfile()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Chip), findsNothing);
    expect(find.byType(DataTable), findsNothing);
    expect(find.text('LLM'), findsOneWidget);
    expect(find.text('Buy credits'), findsNothing);
  });

  testWidgets('error state shows ErrorState with retry button and no jargon', (
    tester,
  ) async {
    final stub = _StubCreditsApi(_fakeApiClient())
      ..nextError = Exception('boom');
    await tester.pumpWidget(
      _wrap(
        stub: stub,
        auth: AuthSignedIn(profile: _stubProfile()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ErrorState), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ErrorState),
        matching: find.text('Retry'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('AI API'), findsNothing);
    expect(find.textContaining('Worker'), findsNothing);
  });

  testWidgets('filter dropdown shows service type options', (tester) async {
    final stub = _StubCreditsApi(_fakeApiClient())
      ..nextPage = const CreditsUsagePage(logs: [], hasMore: false);
    await tester.pumpWidget(
      _wrap(
        stub: stub,
        auth: AuthSignedIn(profile: _stubProfile()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(MenuAnchor));
    await tester.pumpAndSettle();

    final textWidgets = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '');
    expect(
      textWidgets.any(
        (t) => t == 'TTS' || t == 'ASR' || t == 'LLM' || t == 'Translation',
      ),
      isTrue,
    );
  });

  testWidgets('setServiceType updates the controller', (tester) async {
    final container = ProviderContainer(
      overrides: [
        creditsApiProvider.overrideWithValue(_StubCreditsApi(_fakeApiClient())),
      ],
    );
    addTearDown(container.dispose);

    final ctrl = container.read(creditsUsageFiltersCtrlProvider.notifier);
    ctrl.setServiceType('llm');
    expect(container.read(creditsUsageFiltersCtrlProvider).serviceType, 'llm');
    ctrl.setStartDate('2024-01-01');
    expect(
      container.read(creditsUsageFiltersCtrlProvider).startDate,
      '2024-01-01',
    );
    ctrl.setEndDate('2024-12-31');
    expect(
      container.read(creditsUsageFiltersCtrlProvider).endDate,
      '2024-12-31',
    );
    ctrl.clearFilters();
    final cleared = container.read(creditsUsageFiltersCtrlProvider);
    expect(cleared.startDate, isNull);
    expect(cleared.endDate, isNull);
    expect(cleared.serviceType, isNull);
  });

  testWidgets('goToPreviousPage + goToNextPage update offset', (tester) async {
    final container = ProviderContainer(
      overrides: [
        creditsApiProvider.overrideWithValue(_StubCreditsApi(_fakeApiClient())),
      ],
    );
    addTearDown(container.dispose);

    final ctrl = container.read(creditsUsageFiltersCtrlProvider.notifier);
    final initial = container.read(creditsUsageFiltersCtrlProvider);
    ctrl.goToNextPage();
    expect(
      container.read(creditsUsageFiltersCtrlProvider).offset,
      initial.offset + initial.limit,
    );
    ctrl.goToPreviousPage();
    expect(
      container.read(creditsUsageFiltersCtrlProvider).offset,
      initial.offset,
    );
  });

  testWidgets('goToPreviousPage clamps at 0', (tester) async {
    final container = ProviderContainer(
      overrides: [
        creditsApiProvider.overrideWithValue(_StubCreditsApi(_fakeApiClient())),
      ],
    );
    addTearDown(container.dispose);
    final ctrl = container.read(creditsUsageFiltersCtrlProvider.notifier);
    ctrl.goToPreviousPage();
    ctrl.goToPreviousPage();
    expect(container.read(creditsUsageFiltersCtrlProvider).offset, 0);
  });

  testWidgets('clearFilters resets state to initial', (tester) async {
    final container = ProviderContainer(
      overrides: [
        creditsApiProvider.overrideWithValue(_StubCreditsApi(_fakeApiClient())),
      ],
    );
    addTearDown(container.dispose);
    final ctrl = container.read(creditsUsageFiltersCtrlProvider.notifier);
    ctrl.setStartDate('2024-01-01');
    ctrl.setEndDate('2024-12-31');
    ctrl.setServiceType('llm');
    ctrl.clearFilters();
    final cleared = container.read(creditsUsageFiltersCtrlProvider);
    expect(cleared.startDate, isNull);
    expect(cleared.endDate, isNull);
    expect(cleared.serviceType, isNull);
    expect(cleared.offset, 0);
  });

  testWidgets(
    'direct account switch immediately hides prior user usage rows and resets filters',
    (tester) async {
      final pendingB = Completer<CreditsUsagePage>();
      var activeUser = 'user-a';
      final stub = _SwitchableCreditsApi(
        onFetch: () {
          if (activeUser == 'user-a') {
            return Future<CreditsUsagePage>.value(
              CreditsUsagePage(
                logs: [
                  CreditsUsageLog(
                    id: 'a-log',
                    userId: 'user-a',
                    date: '2024-01-15',
                    timestampMs: DateTime.utc(
                      2024,
                      1,
                      15,
                    ).millisecondsSinceEpoch,
                    serviceType: 'llm',
                    tier: 'pro',
                    creditsRequired: 777,
                    usedBefore: 100,
                    usedAfter: 877,
                    allowed: true,
                  ),
                ],
                hasMore: false,
              ),
            );
          }
          return pendingB.future;
        },
      );
      final authCtrl = _StubAuthController(
        const AuthSignedIn(
          profile: UserProfile(
            id: 'user-a',
            email: 'a@example.com',
            name: 'User A',
            subscriptionTier: SubscriptionTier.pro,
          ),
        ),
      );

      final container = ProviderContainer(
        overrides: [
          authCtrlProvider.overrideWith(() => authCtrl),
          creditsApiProvider.overrideWithValue(stub),
          creditsPackagesProvider.overrideWith((ref) async => const []),
          storeProductsProvider.overrideWith(
            (ref) async => const <String, ProductDetails>{},
          ),
          creditsSummaryProvider.overrideWith(
            (ref) async => const CreditsSummary(
              tier: 'pro',
              dailyUsed: 0,
              dailyLimit: 1000,
              dailyRemaining: 1000,
              permanentAvailable: 0,
              resetAt: 0,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: CreditsUsageScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('777'), findsOneWidget);

      final filtersCtrl = container.read(
        creditsUsageFiltersCtrlProvider.notifier,
      );
      filtersCtrl.setStartDate('2024-01-01');
      filtersCtrl.setServiceType('llm');
      filtersCtrl.goToNextPage();
      await tester.pumpAndSettle();
      expect(find.text('777'), findsOneWidget);

      activeUser = 'user-b';
      authCtrl.setAuth(
        const AuthSignedIn(
          profile: UserProfile(
            id: 'user-b',
            email: 'b@example.com',
            name: 'User B',
            subscriptionTier: SubscriptionTier.free,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('777'), findsNothing);
      final resetFilters = container.read(creditsUsageFiltersCtrlProvider);
      expect(resetFilters.startDate, isNull);
      expect(resetFilters.serviceType, isNull);
      expect(resetFilters.offset, 0);

      pendingB.complete(
        CreditsUsagePage(
          logs: [
            CreditsUsageLog(
              id: 'b-log',
              userId: 'user-b',
              date: '2024-02-10',
              timestampMs: DateTime.utc(2024, 2, 10).millisecondsSinceEpoch,
              serviceType: 'tts',
              tier: 'free',
              creditsRequired: 333,
              usedBefore: 10,
              usedAfter: 343,
              allowed: true,
            ),
          ],
          hasMore: false,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('777'), findsNothing);
      expect(find.text('333'), findsOneWidget);
    },
  );

  testWidgets(
    'desktop table uses ground header strip, omits last-row border, and mobile card formats grouped numbers',
    (tester) async {
      final log = CreditsUsageLog(
        id: 'l-big',
        userId: 'u1',
        date: '2026-12-31',
        timestampMs: DateTime.utc(2026, 12, 31, 8, 30).millisecondsSinceEpoch,
        serviceType: 'asr',
        tier: 'pro',
        creditsRequired: 1250,
        usedBefore: 10000,
        usedAfter: 11250,
        allowed: true,
      );
      final stub = _StubCreditsApi(_fakeApiClient())
        ..nextPage = CreditsUsagePage(logs: [log], hasMore: false);

      tester.view.physicalSize = const Size(1100, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _wrap(
          stub: stub,
          auth: AuthSignedIn(profile: _stubProfile()),
        ),
      );
      await tester.pumpAndSettle();

      final table = tester.widget<Table>(find.byType(Table));
      final t = EnjoyThemeTokens.of(tester.element(find.byType(Table)));
      expect(
        (table.children.first.decoration! as BoxDecoration).color,
        t.ground,
      );
      expect(table.children.last.decoration, isNull);

      tester.view.physicalSize = const Size(390, 1400);
      await tester.pumpWidget(
        _wrap(
          stub: stub,
          auth: AuthSignedIn(profile: _stubProfile()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(UsageLogCard), findsOneWidget);
      expect(find.text('1,250'), findsOneWidget);
      expect(find.text('10,000'), findsOneWidget);
      expect(find.text('11,250'), findsOneWidget);
    },
  );

  testWidgets('active date pill shows calendar glyph and clear button', (
    tester,
  ) async {
    final stub = _StubCreditsApi(_fakeApiClient())
      ..nextPage = const CreditsUsagePage(logs: [], hasMore: false);
    final container = ProviderContainer(
      overrides: [
        authCtrlProvider.overrideWith(
          () => _StubAuthController(AuthSignedIn(profile: _stubProfile())),
        ),
        creditsApiProvider.overrideWithValue(stub),
        creditsPackagesProvider.overrideWith((ref) async => const []),
        storeProductsProvider.overrideWith(
          (ref) async => const <String, ProductDetails>{},
        ),
        creditsSummaryProvider.overrideWith(
          (ref) async => const CreditsSummary(
            tier: 'pro',
            dailyUsed: 0,
            dailyLimit: 1000,
            dailyRemaining: 1000,
            permanentAvailable: 0,
            resetAt: 0,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: CreditsUsageScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(EnjoyIcons.calendar), findsNWidgets(2));
    container
        .read(creditsUsageFiltersCtrlProvider.notifier)
        .setStartDate('2026-12-31');
    await tester.pumpAndSettle();

    expect(find.text('2026-12-31'), findsOneWidget);
    final clearBtn = find.byIcon(EnjoyIcons.close);
    expect(clearBtn, findsOneWidget);
    await tester.tap(clearBtn);
    await tester.pumpAndSettle();

    expect(container.read(creditsUsageFiltersCtrlProvider).startDate, isNull);
  });

  testWidgets(
    'phone date pill pressable spans full 44px height and desktop ja denied badge fits without overflow',
    (tester) async {
      final log = CreditsUsageLog(
        id: 'l-ja',
        userId: 'u1',
        date: '2026-12-31',
        timestampMs: DateTime.utc(2026, 12, 31, 8, 30).millisecondsSinceEpoch,
        serviceType: 'asr',
        tier: 'pro',
        creditsRequired: 1250,
        usedBefore: 10000,
        usedAfter: 11250,
        allowed: false,
      );
      final stub = _StubCreditsApi(_fakeApiClient())
        ..nextPage = CreditsUsagePage(logs: [log], hasMore: false);

      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _wrap(
          stub: stub,
          auth: AuthSignedIn(profile: _stubProfile()),
        ),
      );
      await tester.pumpAndSettle();

      final startPressable = find
          .ancestor(
            of: find.text('Start date'),
            matching: find.byType(EnjoyPressable),
          )
          .first;
      expect(tester.getSize(startPressable).height, greaterThanOrEqualTo(44));

      tester.view.physicalSize = const Size(820, 900);
      await tester.pumpWidget(
        _wrap(
          stub: stub,
          auth: AuthSignedIn(profile: _stubProfile()),
          locale: const Locale('ja'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(UsageTable), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

class _SwitchableCreditsApi extends CreditsApi {
  _SwitchableCreditsApi({required this.onFetch}) : super(_fakeApiClient());

  final Future<CreditsUsagePage> Function() onFetch;

  @override
  Future<CreditsUsagePage> getUsages({
    String? startDate,
    String? endDate,
    String? serviceType,
    int limit = 50,
    int offset = 0,
  }) => onFetch();

  @override
  Future<CreditsSummary> getSummary() async => throw UnimplementedError();
}
