import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:drift/native.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/ai/application/ai_modality_config_controller.dart';
import 'package:enjoy_player/features/ai/data/ai_modality_config_repository.dart';
import 'package:enjoy_player/features/ai/domain/byok_config_validator.dart';
import 'package:enjoy_player/features/ai/presentation/settings/ai_providers_screen.dart';
import 'package:enjoy_player/features/ai/presentation/settings/widgets/modality_provider_card.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/fake_byok_secret_store.dart';

Widget buildHost(ProviderContainer container) {
  return UncontrolledProviderScope(
    container: container,
    child: const MaterialApp(
      localizationsDelegates: [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: AiProvidersScreen(),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
    final fakeSecrets = FakeByokSecretStore.fixed(null);
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        deviceGlobalAppDatabaseProvider.overrideWithValue(db),
        aiModalityConfigRepositoryProvider.overrideWith(
          (ref) => AiModalityConfigRepository(
            ref.watch(appDatabaseProvider),
            fakeSecrets,
            const ByokConfigValidator(),
          ),
        ),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  testWidgets(
    'AiProvidersScreen renders title and four ModalityProviderCards',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 1800));
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(buildHost(container));
      await tester.pumpAndSettle();

      expect(find.byType(AppBar), findsOneWidget);
      expect(find.byType(ModalityProviderCard), findsNWidgets(4));
    },
  );

  testWidgets(
    'AiProvidersScreen consolidates privacy and Craft cloud callouts',
    (tester) async {
      await tester.pumpWidget(buildHost(container));
      await tester.pumpAndSettle();

      expect(find.byIcon(EnjoyIcons.shield), findsOneWidget);
      expect(find.byIcon(EnjoyIcons.cloud), findsOneWidget);

      final shieldBanner = find.ancestor(
        of: find.byIcon(EnjoyIcons.shield),
        matching: find.byType(DecoratedBox),
      );
      final cloudBanner = find.ancestor(
        of: find.byIcon(EnjoyIcons.cloud),
        matching: find.byType(DecoratedBox),
      );
      expect(shieldBanner.first, isNotNull);
      expect(
        tester.element(shieldBanner.first),
        same(tester.element(cloudBanner.first)),
      );
    },
  );

  testWidgets(
    'AiProvidersScreen passes hub card width so 760px viewport stays single-column',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(760, 1400));
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(buildHost(container));
      await tester.pumpAndSettle();

      final llmCard = tester.widget<ModalityProviderCard>(
        find.byType(ModalityProviderCard).first,
      );
      expect(llmCard.paneWidth, 680);
    },
  );
}
