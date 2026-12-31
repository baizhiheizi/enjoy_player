import 'package:drift/native.dart';
import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/lookup/domain/lookup_request.dart';
import 'package:enjoy_player/features/vocabulary/domain/media_vocabulary_context.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:enjoy_player/features/vocabulary/presentation/add_to_vocabulary_control.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  LookupRequest request({
    String text = 'hello',
    int start = 1000,
    int duration = 2000,
  }) {
    return LookupRequest(
      selectedText: text,
      sourceLanguage: 'en-US',
      targetLanguage: 'zh-CN',
      mediaVocabularyContext: MediaVocabularyContext(
        text: 'Hello world.',
        sourceType: VocabularySourceType.video,
        sourceId: 'vid-1',
        locator: MediaLocator(start: start, duration: duration),
      ),
    );
  }

  Widget harness(
    LookupRequest req, {
    bool asPill = false,
    bool expand = false,
  }) {
    return ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: MaterialApp(
        theme: buildAppTheme(Brightness.light),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: AddToVocabularyControl(
            request: req,
            asPill: asPill,
            expand: expand,
          ),
        ),
      ),
    );
  }

  testWidgets('shows Add to Vocabulary then Already in after tap', (
    tester,
  ) async {
    await tester.pumpWidget(harness(request()));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Add to Vocabulary'), findsOneWidget);
    expect(find.byIcon(EnjoyIcons.bookmarkAdd), findsOneWidget);
    await tester.tap(find.byTooltip('Add to Vocabulary'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Already in Vocabulary'), findsOneWidget);
    expect(find.byIcon(EnjoyIcons.bookmarkFill), findsOneWidget);
  });

  testWidgets('Add Context when locator differs', (tester) async {
    await tester.pumpWidget(harness(request(start: 1000)));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add to Vocabulary'));
    await tester.pumpAndSettle();

    await tester.pumpWidget(harness(request(start: 5000)));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Add Context'), findsOneWidget);
    expect(find.byIcon(EnjoyIcons.bookmarkAdd), findsOneWidget);
  });

  testWidgets('cancel delete leaves item', (tester) async {
    await tester.pumpWidget(harness(request()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add to Vocabulary'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Already in Vocabulary'));
    await tester.pumpAndSettle();
    expect(find.text('Remove from vocabulary?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Already in Vocabulary'), findsOneWidget);
  });

  testWidgets('confirm delete returns to Add', (tester) async {
    await tester.pumpWidget(harness(request()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add to Vocabulary'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Already in Vocabulary'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Add to Vocabulary'), findsOneWidget);
  });

  testWidgets('asPill renders Save, Saved, and distinctly tinted Add Context', (
    tester,
  ) async {
    final tokens = buildAppTheme(Brightness.light)
        .extension<EnjoyThemeTokens>()!;

    await tester.pumpWidget(harness(request(start: 1000), asPill: true));
    expect(find.text('Save'), findsOneWidget);
    final loadingPressable = tester.widget<EnjoyPressable>(
      find.descendant(
        of: find.byType(AddToVocabularyControl),
        matching: find.byType(EnjoyPressable),
      ),
    );
    expect(loadingPressable.onTap, isNull);
    await tester.pumpAndSettle();

    expect(find.text('Save'), findsOneWidget);
    final saveBox = tester.widget<DecoratedBox>(
      find
          .descendant(
            of: find.byType(AddToVocabularyControl),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    expect((saveBox.decoration as ShapeDecoration).color, tokens.sunk);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Saved'), findsOneWidget);
    final savedBox = tester.widget<DecoratedBox>(
      find
          .descendant(
            of: find.byType(AddToVocabularyControl),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    final savedDeco = savedBox.decoration as ShapeDecoration;
    expect(savedDeco.color, tokens.brandSoft);
    expect(
      (savedDeco.shape as RoundedSuperellipseBorder).side,
      BorderSide.none,
    );

    await tester.pumpWidget(harness(request(start: 5000), asPill: true));
    await tester.pumpAndSettle();

    expect(find.text('Add Context'), findsOneWidget);
    final ctxBox = tester.widget<DecoratedBox>(
      find
          .descendant(
            of: find.byType(AddToVocabularyControl),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    final ctxDeco = ctxBox.decoration as ShapeDecoration;
    expect(ctxDeco.color, tokens.brandSoft);
    expect(
      (ctxDeco.shape as RoundedSuperellipseBorder).side.color,
      tokens.brandInk.withValues(alpha: 0.35),
    );
  });
}
