import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/features/ai/domain/models/dictionary_result.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_ai_error.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_explanation_codec.dart';
import 'package:enjoy_player/features/vocabulary/presentation/widgets/vocabulary_flashcard_dictionary_tab.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

class _AuthSignedInCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(
    profile: UserProfile(id: 'test-user', email: 't@example.com', name: 'Test'),
  );
}

class _AuthSignedOutCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedOut();
}

Widget _wrap(Widget child, {required List<Override> overrides}) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));

  testWidgets('auto-fetches dictionary when signed in and cache empty', (
    tester,
  ) async {
    var fetchCount = 0;
    await tester.pumpWidget(
      _wrap(
        FlashcardDictionaryTab(
          explanation: null,
          fetchInFlight: false,
          error: null,
          onFetch: () => fetchCount++,
        ),
        overrides: [authCtrlProvider.overrideWith(_AuthSignedInCtrl.new)],
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump();

    expect(fetchCount, 1);
    expect(find.byType(LoadingIcon), findsOneWidget);
    expect(find.text(l10n.vocabularyDictionaryLoading), findsOneWidget);
    expect(find.text(l10n.vocabularyDictionaryNotAvailable), findsNothing);
    expect(find.text('Look up dictionary'), findsNothing);
  });

  testWidgets(
    'a server placeholder loads but an empty result waits for retry',
    (tester) async {
      expect(decodeDictionaryExplanation('{}'), isNull);
      var calls = 0;
      await tester.pumpWidget(
        _wrap(
          FlashcardDictionaryTab(
            explanation: '{"senses":[]}',
            fetchInFlight: false,
            error: null,
            onFetch: () => calls++,
          ),
          overrides: [authCtrlProvider.overrideWith(_AuthSignedInCtrl.new)],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.vocabularyDictionaryNotAvailable), findsOneWidget);
      expect(calls, 0);
      await tester.tap(find.text(l10n.retry));
      expect(calls, 1);
    },
  );

  testWidgets('shows loading while fetch is in flight', (tester) async {
    await tester.pumpWidget(
      _wrap(
        FlashcardDictionaryTab(
          explanation: null,
          fetchInFlight: true,
          error: null,
          onFetch: () {},
        ),
        overrides: [authCtrlProvider.overrideWith(_AuthSignedInCtrl.new)],
      ),
    );
    await tester.pump();

    expect(find.byType(LoadingIcon), findsOneWidget);
    expect(find.text('Look up dictionary'), findsNothing);
  });

  testWidgets('shows retry only after a failed fetch', (tester) async {
    var fetchCount = 0;
    await tester.pumpWidget(
      _wrap(
        FlashcardDictionaryTab(
          explanation: null,
          fetchInFlight: false,
          error: 'fetch_failed',
          onFetch: () => fetchCount++,
        ),
        overrides: [authCtrlProvider.overrideWith(_AuthSignedInCtrl.new)],
      ),
    );
    await tester.pump();

    expect(find.text('Look up dictionary'), findsOneWidget);
    expect(find.byType(LoadingIcon), findsNothing);
    expect(fetchCount, 0);

    await tester.tap(find.text('Look up dictionary'));
    await tester.pump();
    expect(fetchCount, 1);
  });

  testWidgets('a credits rejection shows the credits message and the CTA', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        FlashcardDictionaryTab(
          explanation: null,
          fetchInFlight: false,
          error: kVocabularyAiErrorCredits,
          onFetch: () {},
        ),
        overrides: [authCtrlProvider.overrideWith(_AuthSignedInCtrl.new)],
      ),
    );
    await tester.pump();

    expect(
      find.text(l10n.subscriptionCreditsLimitMessageWithPackages),
      findsOneWidget,
    );
    expect(find.text(l10n.subscriptionViewPlansAndPackages), findsOneWidget);
    expect(find.text(l10n.vocabularyAiFetchFailed), findsNothing);
  });

  testWidgets('a non-credits failure shows the generic message and no CTA', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        FlashcardDictionaryTab(
          explanation: null,
          fetchInFlight: false,
          error: kVocabularyAiErrorFetchFailed,
          onFetch: () {},
        ),
        overrides: [authCtrlProvider.overrideWith(_AuthSignedInCtrl.new)],
      ),
    );
    await tester.pump();

    expect(find.text(l10n.vocabularyAiFetchFailed), findsOneWidget);
    expect(
      find.text(l10n.subscriptionCreditsLimitMessageWithPackages),
      findsNothing,
    );
    expect(find.text(l10n.subscriptionViewPlansAndPackages), findsNothing);
  });

  testWidgets('does not auto-fetch when signed out', (tester) async {
    var fetchCount = 0;
    await tester.pumpWidget(
      _wrap(
        FlashcardDictionaryTab(
          explanation: null,
          fetchInFlight: false,
          error: null,
          onFetch: () => fetchCount++,
        ),
        overrides: [authCtrlProvider.overrideWith(_AuthSignedOutCtrl.new)],
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(fetchCount, 0);
    expect(find.byType(LoadingIcon), findsNothing);
  });

  testWidgets('renders cached dictionary without fetching', (tester) async {
    var fetchCount = 0;
    final cached = encodeDictionaryExplanation(
      const DictionaryResult(
        word: 'hello',
        sourceLanguage: 'en',
        targetLanguage: 'zh',
        senses: [DictionarySense(definition: 'A greeting.', translation: '你好')],
      ),
    );
    await tester.pumpWidget(
      _wrap(
        FlashcardDictionaryTab(
          explanation: cached,
          fetchInFlight: false,
          error: null,
          onFetch: () => fetchCount++,
        ),
        overrides: [authCtrlProvider.overrideWith(_AuthSignedInCtrl.new)],
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(fetchCount, 0);
    expect(find.text('A greeting.'), findsOneWidget);
    expect(find.text('你好'), findsOneWidget);
  });
}
