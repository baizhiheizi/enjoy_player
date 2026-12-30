@Tags(['perf'])
library;

import 'dart:io';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/cache/lru_store.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/ai/application/ai_capability_providers.dart';
import 'package:enjoy_player/features/ai/application/ai_kind_policies.dart';
import 'package:enjoy_player/features/ai/application/ai_result_cache.dart';
import 'package:enjoy_player/features/ai/domain/ai_kind.dart';
import 'package:enjoy_player/features/ai/domain/capabilities/contextual_translation_capability.dart';
import 'package:enjoy_player/features/ai/domain/capabilities/dictionary_capability.dart';
import 'package:enjoy_player/features/ai/domain/capabilities/translation_capability.dart';
import 'package:enjoy_player/features/ai/domain/models/contextual_translation_result.dart';
import 'package:enjoy_player/features/ai/domain/models/dictionary_result.dart';
import 'package:enjoy_player/features/ai/domain/models/translation_result.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/auth_required_callout.dart';
import 'package:enjoy_player/features/lookup/application/lookup_credits_exhausted_provider.dart';
import 'package:enjoy_player/features/lookup/application/lookup_section_providers.dart';
import 'package:enjoy_player/features/lookup/domain/lookup_request.dart';
import 'package:enjoy_player/features/lookup/presentation/dictionary_lookup_sheet.dart';
import 'package:enjoy_player/features/lookup/presentation/sections/contextual_translation_lookup_section.dart';
import 'package:enjoy_player/features/lookup/presentation/sections/dictionary_lookup_section.dart';
import 'package:enjoy_player/features/lookup/presentation/sections/translation_lookup_section.dart';
import 'package:enjoy_player/features/lookup/presentation/widgets/lookup_ai_section_card.dart';
import 'package:enjoy_player/features/lookup/presentation/widgets/lookup_section_shimmer.dart';
import 'package:enjoy_player/features/vocabulary/domain/media_vocabulary_context.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _SignedInAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(
    profile: UserProfile(id: 'u1', email: 'u1@example.com', name: 'Tester'),
  );
}

class _CountingTranslationCapability implements TranslationCapability {
  _CountingTranslationCapability(this._result);

  final TranslationResult _result;
  int calls = 0;

  @override
  Future<TranslationResult> translate({
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
    bool? forceRefresh,
  }) async {
    calls++;
    return _result;
  }
}

class _CountingDictionaryCapability implements DictionaryCapability {
  _CountingDictionaryCapability(this._result);

  final DictionaryResult _result;
  int calls = 0;

  @override
  Future<DictionaryResult> lookupDictionary({
    required String word,
    required String sourceLanguage,
    required String targetLanguage,
    bool? forceRefresh,
  }) async {
    calls++;
    return _result;
  }
}

class _CountingContextualCapability implements ContextualTranslationCapability {
  _CountingContextualCapability(this._result);

  final ContextualTranslationResult _result;
  int calls = 0;

  @override
  Future<ContextualTranslationResult> translate({
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
    String? context,
  }) async {
    calls++;
    return _result;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'LookupRequest, LookupSourceContext, and MediaVocabularyContext support value equality',
    () {
      const m1 = MediaVocabularyContext(
        text: 'I went to the bank.',
        sourceType: VocabularySourceType.audio,
        sourceId: 'a1',
        locator: MediaLocator(start: 1200, duration: 2200),
      );
      const m2 = MediaVocabularyContext(
        text: 'I went to the bank.',
        sourceType: VocabularySourceType.audio,
        sourceId: 'a1',
        locator: MediaLocator(start: 1200, duration: 2200),
      );
      expect(m1, equals(m2));
      expect(m1.hashCode, equals(m2.hashCode));

      const s1 = LookupSourceContext(
        isVideo: false,
        startMs: 1200,
        lineText: 'line',
      );
      const s2 = LookupSourceContext(
        isVideo: false,
        startMs: 1200,
        lineText: 'line',
      );
      expect(s1, equals(s2));
      expect(s1.hashCode, equals(s2.hashCode));

      const r1 = LookupRequest(
        selectedText: 'bank',
        sourceLanguage: 'en',
        targetLanguage: 'zh',
        contextualContext: 'I went to the bank.',
        mediaVocabularyContext: m1,
        sourceContext: s1,
      );
      const r2 = LookupRequest(
        selectedText: 'bank',
        sourceLanguage: 'en',
        targetLanguage: 'zh',
        contextualContext: 'I went to the bank.',
        mediaVocabularyContext: m2,
        sourceContext: s2,
      );
      expect(r1, equals(r2));
      expect(r1.hashCode, equals(r2.hashCode));
    },
  );

  testWidgets(
    'Translation, Dictionary, and Contextual sections render warm L1 hits with 0 shimmer frames',
    (tester) async {
      final trCache = AiResultCache<TranslationResult>(
        dao: db.aiCacheDao,
        l1: L1Store<String, TranslationResult>(
          capacity: 16,
          ttl: const Duration(minutes: 30),
        ),
        policies: defaultAiKindPolicies,
        fromJson: TranslationResult.fromJson,
        toJson: (v) => v.toJson(),
      );
      final dictCache = AiResultCache<DictionaryResult>(
        dao: db.aiCacheDao,
        l1: L1Store<String, DictionaryResult>(
          capacity: 16,
          ttl: const Duration(minutes: 30),
        ),
        policies: defaultAiKindPolicies,
        fromJson: DictionaryResult.fromJson,
        toJson: (v) => v.toJson(),
      );
      final ctxCache = AiResultCache<ContextualTranslationResult>(
        dao: db.aiCacheDao,
        l1: L1Store<String, ContextualTranslationResult>(
          capacity: 16,
          ttl: const Duration(minutes: 30),
        ),
        policies: defaultAiKindPolicies,
        fromJson: ContextualTranslationResult.fromJson,
        toJson: (v) => v.toJson(),
      );

      const request = LookupRequest(
        selectedText: 'serendipity',
        sourceLanguage: 'en',
        targetLanguage: 'zh',
        contextualContext: 'Finding this book was pure serendipity.',
      );

      await trCache.remember(
        kind: AiKind.translation,
        key: lookupTranslationCacheKey(
          const LookupTranslationParams(
            text: 'serendipity',
            sourceLanguage: 'en',
            targetLanguage: 'zh',
          ),
        ),
        value: const TranslationResult(
          translatedText: '意外发现珍宝的运气',
          targetLanguage: 'zh',
        ),
      );
      await dictCache.remember(
        kind: AiKind.dictionary,
        key: lookupDictionaryCacheKey(
          const LookupDictionaryParams(
            text: 'serendipity',
            sourceLanguage: 'en',
            targetLanguage: 'zh',
          ),
        ),
        value: const DictionaryResult(
          word: 'serendipity',
          sourceLanguage: 'en',
          targetLanguage: 'zh',
          senses: [DictionarySense(definition: 'fortunate accident')],
        ),
      );
      await ctxCache.remember(
        kind: AiKind.contextualTranslation,
        key: lookupContextualTranslationCacheKey(
          const LookupContextualParams(
            text: 'serendipity',
            sourceLanguage: 'en',
            targetLanguage: 'zh',
            context: 'Finding this book was pure serendipity.',
          ),
        ),
        value: const ContextualTranslationResult(
          translatedText: '找到这本书纯属机缘巧合。',
        ),
      );

      final trCap = _CountingTranslationCapability(
        const TranslationResult(translatedText: 'remote', targetLanguage: 'zh'),
      );
      final dictCap = _CountingDictionaryCapability(
        const DictionaryResult(
          word: 'serendipity',
          sourceLanguage: 'en',
          targetLanguage: 'zh',
          senses: [],
        ),
      );
      final ctxCap = _CountingContextualCapability(
        const ContextualTranslationResult(translatedText: 'remote'),
      );

      final container = ProviderContainer(
        overrides: [
          authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
          appDatabaseProvider.overrideWithValue(db),
          aiTranslationCacheProvider.overrideWithValue(trCache),
          aiDictionaryCacheProvider.overrideWithValue(dictCache),
          aiContextualTranslationCacheProvider.overrideWithValue(ctxCache),
          translationCapabilityProvider.overrideWithValue(trCap),
          dictionaryCapabilityProvider.overrideWithValue(dictCap),
          contextualTranslationCapabilityProvider.overrideWithValue(ctxCap),
        ],
      );
      addTearDown(container.dispose);
      await container.read(authCtrlProvider.future);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    TranslationLookupSection(request: request),
                    DictionaryLookupSection(request: request),
                    ContextualTranslationLookupSection(request: request),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.byType(LookupSectionShimmer), findsNothing);
      expect(find.text('意外发现珍宝的运气'), findsOneWidget);

      final dictCtx = tester.element(find.byType(DictionaryLookupSection));
      final l10n = AppLocalizations.of(dictCtx)!;

      await tester.tap(find.text(l10n.lookupSectionDictionary));
      await tester.pump();
      expect(find.byType(LookupSectionShimmer), findsNothing);
      expect(find.textContaining('fortunate accident'), findsWidgets);

      await tester.tap(find.text('Contextual translation'));
      await tester.pump();
      expect(find.byType(LookupSectionShimmer), findsNothing);
      expect(find.textContaining('机缘巧合'), findsWidgets);
      expect(trCap.calls, 0);
      expect(dictCap.calls, 0);
      expect(ctxCap.calls, 0);
    },
  );

  testWidgets(
    'lookupCreditsExhaustedProvider updates banner without rebuilding sibling section',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final trCache = AiResultCache<TranslationResult>(
        dao: db.aiCacheDao,
        l1: L1Store<String, TranslationResult>(
          capacity: 16,
          ttl: const Duration(minutes: 30),
        ),
        policies: defaultAiKindPolicies,
        fromJson: TranslationResult.fromJson,
        toJson: (v) => v.toJson(),
      );
      const request = LookupRequest(
        selectedText: 'hello',
        sourceLanguage: 'en',
        targetLanguage: 'zh',
      );
      await trCache.remember(
        kind: AiKind.translation,
        key: lookupTranslationCacheKey(
          const LookupTranslationParams(
            text: 'hello',
            sourceLanguage: 'en',
            targetLanguage: 'zh',
          ),
        ),
        value: const TranslationResult(
          translatedText: '你好',
          targetLanguage: 'zh',
        ),
      );

      var sectionBodyBuilds = 0;
      final container = ProviderContainer(
        overrides: [
          authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
          appDatabaseProvider.overrideWithValue(db),
          aiTranslationCacheProvider.overrideWithValue(trCache),
          translationCapabilityProvider.overrideWithValue(
            _CountingTranslationCapability(
              const TranslationResult(
                translatedText: '你好',
                targetLanguage: 'zh',
              ),
            ),
          ),
          dictionaryCapabilityProvider.overrideWithValue(
            _CountingDictionaryCapability(
              const DictionaryResult(
                word: 'hello',
                sourceLanguage: 'en',
                targetLanguage: 'zh',
                senses: [DictionarySense(definition: 'greeting')],
              ),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Column(
                children: [
                  LookupAiSectionCard<TranslationResult>(
                    title: 'Translation',
                    initiallyExpanded: true,
                    leading: const Icon(Icons.translate),
                    surface: AuthRequiredSurface.lookupTranslation,
                    section: LookupSectionId.translation,
                    provider: lookupSheetTranslationProvider(
                      const LookupTranslationParams(
                        text: 'hello',
                        sourceLanguage: 'en',
                        targetLanguage: 'zh',
                      ),
                    ),
                    peekInitialData: () => trCache.peek(
                      kind: AiKind.translation,
                      key: lookupTranslationCacheKey(
                        const LookupTranslationParams(
                          text: 'hello',
                          sourceLanguage: 'en',
                          targetLanguage: 'zh',
                        ),
                      ),
                    ),
                    onRetry: () {},
                    bodyBuilder: (context, data, value) {
                      sectionBodyBuilds++;
                      return Text(data.translatedText);
                    },
                  ),
                  const Expanded(
                    child: DictionaryLookupSheet(request: request),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final buildsBefore = sectionBodyBuilds;

      container
          .read(lookupCreditsExhaustedProvider.notifier)
          .report(
            LookupSectionId.dictionary,
            'AI credits are exhausted for today.',
          );
      await tester.pump();

      expect(find.text('AI credits are exhausted for today.'), findsOneWidget);
      expect(sectionBodyBuilds, buildsBefore);
    },
  );

  test(
    'lookupSheetTranslation L1 peek short-circuit A/B microbenchmark (1000 lookups)',
    skip: 'Local-only microbenchmark; run with --run-skipped.',
    () async {
      final mode = Platform.environment['LOOKUP_L1_BENCH_MODE'] ?? 'l1_fast';
      final l1 = L1Store<String, TranslationResult>(
        capacity: mode == 'l2_sqlite' ? 1 : 64,
        ttl: const Duration(minutes: 30),
      );
      final cache = AiResultCache<TranslationResult>(
        dao: db.aiCacheDao,
        l1: l1,
        policies: defaultAiKindPolicies,
        fromJson: TranslationResult.fromJson,
        toJson: (v) => v.toJson(),
      );
      final cap = _CountingTranslationCapability(
        const TranslationResult(translatedText: '你好', targetLanguage: 'zh'),
      );
      const params = LookupTranslationParams(
        text: 'serendipity',
        sourceLanguage: 'en',
        targetLanguage: 'zh',
      );
      await cache.remember(
        kind: AiKind.translation,
        key: lookupTranslationCacheKey(params),
        value: const TranslationResult(
          translatedText: '你好',
          targetLanguage: 'zh',
        ),
      );

      final container = ProviderContainer(
        overrides: [
          aiTranslationCacheProvider.overrideWithValue(cache),
          translationCapabilityProvider.overrideWithValue(cap),
        ],
      );
      addTearDown(container.dispose);

      const iterations = 1000;
      const evictValue = TranslationResult(
        translatedText: 'evict',
        targetLanguage: 'zh',
      );
      for (var i = 0; i < 50; i++) {
        if (mode == 'l2_sqlite') {
          l1.put('evict', evictValue);
        }
        container.invalidate(lookupSheetTranslationProvider(params));
        await container.read(lookupSheetTranslationProvider(params).future);
      }

      final sw = Stopwatch()..start();
      for (var i = 0; i < iterations; i++) {
        if (mode == 'l2_sqlite') {
          l1.put('evict', evictValue);
        }
        container.invalidate(lookupSheetTranslationProvider(params));
        await container.read(lookupSheetTranslationProvider(params).future);
      }
      sw.stop();

      // ignore: avoid_print
      print(
        'LOOKUP_L1_BENCH[$mode]: ${sw.elapsedMicroseconds} us for $iterations lookups '
        '(${(sw.elapsedMicroseconds / iterations).toStringAsFixed(1)} us/lookup, '
        'remoteCalls=${cap.calls})',
      );
    },
  );
}
