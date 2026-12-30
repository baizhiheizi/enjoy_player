import 'dart:async';
import 'dart:io';

import 'package:enjoy_player/app.dart';
import 'package:enjoy_player/data/files/bounded_disk_cache.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_cache.dart';
import 'package:enjoy_player/features/speech_dna/application/speech_dna_audio_preview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import '../../helpers/temp_dir_cleanup.dart';
import '../../support/test_path_provider.dart';

final class _FakeAuthCtrl extends AuthCtrl {
  _FakeAuthCtrl(this._initial);

  final AuthState _initial;

  @override
  Future<AuthState> build() async => _initial;

  void emitState(AuthState next) {
    state = AsyncData(next);
  }
}

UserProfile _profile(String id) =>
    UserProfile(id: id, name: 'User $id', email: '$id@example.test');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'BoundedDiskCache expires stale entries and evicts LRU over maxBytes',
    () async {
      final dir = Directory.systemTemp.createTempSync('bounded_disk_cache_');
      addTearDown(() => deleteTempDir(dir));

      final now = DateTime.utc(2026, 6, 10, 12);
      final cache = BoundedDiskCache(
        resolveDir: () async => dir,
        maxBytes: 10,
        maxAge: const Duration(days: 7),
        clock: () => now,
      );

      final expired = File(p.join(dir.path, 'expired.mp3'))
        ..writeAsBytesSync([1, 2, 3, 4]);
      expired.setLastModifiedSync(now.subtract(const Duration(days: 8)));

      final stalePart = File(p.join(dir.path, 'stale.mp3.part'))
        ..writeAsBytesSync([9, 9]);
      stalePart.setLastModifiedSync(now.subtract(const Duration(days: 8)));

      final oldest = File(p.join(dir.path, 'oldest.mp3'))
        ..writeAsBytesSync([1, 2, 3, 4, 5]);
      oldest.setLastModifiedSync(now.subtract(const Duration(days: 3)));

      final newest = File(p.join(dir.path, 'newest.mp3'))
        ..writeAsBytesSync([1, 2, 3, 4, 5, 6]);
      newest.setLastModifiedSync(now.subtract(const Duration(days: 1)));

      await cache.touch(oldest);
      await cache.prune();

      expect(expired.existsSync(), isFalse);
      expect(stalePart.existsSync(), isFalse);
      expect(newest.existsSync(), isFalse);
      expect(oldest.existsSync(), isTrue);

      await cache.clear();
      expect(oldest.existsSync(), isFalse);
    },
  );

  test(
    'CraftAudioCache touches hits, enforces byte cap, and clears on sign-out',
    () async {
      final original = PathProviderPlatform.instance;
      final root = Directory.systemTemp.createTempSync('craft_cache_bound_');
      PathProviderPlatform.instance = TestPathProvider(root.path);
      addTearDown(() {
        PathProviderPlatform.instance = original;
        deleteTempDir(root);
      });

      final cacheDir = Directory(p.join(root.path, 'craft_cache'));
      var now = DateTime.utc(2026, 6, 10, 12);
      final cache = CraftAudioCache(
        httpClient: MockClient(
          (_) async => http.Response.bytes([1, 2, 3, 4, 5, 6], 200),
        ),
        resolveCacheDir: () async => cacheDir,
        maxBytes: 12,
        maxAge: const Duration(days: 30),
        clock: () => now,
      );

      final f1 = await cache.getOrDownload('https://example.test/1.mp3');
      now = now.add(const Duration(minutes: 1));
      final f2 = await cache.getOrDownload('https://example.test/2.mp3');
      now = now.add(const Duration(minutes: 1));
      await cache.getOrDownload('https://example.test/1.mp3');
      now = now.add(const Duration(minutes: 1));
      final f3 = await cache.getOrDownload('https://example.test/3.mp3');

      expect(f1.existsSync(), isTrue);
      expect(f2.existsSync(), isFalse);
      expect(f3.existsSync(), isTrue);

      final authCtrl = _FakeAuthCtrl(AuthSignedIn(profile: _profile('u1')));
      final container = ProviderContainer(
        overrides: [authCtrlProvider.overrideWith(() => authCtrl)],
      );
      addTearDown(container.dispose);
      await container.read(authCtrlProvider.future);

      final defaultCache = container.read(craftAudioCacheProvider);
      final defaultFile =
          File(p.join(root.path, '.os_cache', 'craft_cache', 'u1', 'user.mp3'))
            ..createSync(recursive: true)
            ..writeAsBytesSync([1, 2, 3]);
      expect(defaultFile.existsSync(), isTrue);
      authCtrl.emitState(const AuthSignedOut());
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(defaultFile.existsSync(), isFalse);
      await defaultCache.clear();
    },
  );

  test(
    'SpeechDnaAudioCache enforces byte cap and clears on sign-out',
    () async {
      final original = PathProviderPlatform.instance;
      final root = Directory.systemTemp.createTempSync('speech_dna_bound_');
      PathProviderPlatform.instance = TestPathProvider(root.path);
      addTearDown(() {
        PathProviderPlatform.instance = original;
        deleteTempDir(root);
      });

      final cacheDir = Directory(p.join(root.path, 'speech_dna_test_cap'));
      var now = DateTime.utc(2026, 6, 10, 12);
      final capped = SpeechDnaAudioCache(
        httpClient: MockClient(
          (_) async => http.Response.bytes([1, 2, 3, 4, 5, 6], 200),
        ),
        resolveCacheDir: () async => cacheDir,
        maxBytes: 12,
        maxAge: const Duration(days: 14),
        clock: () => now,
      );
      final f1 = await capped.resolvePlayableFile('https://example.test/1.wav');
      now = now.add(const Duration(minutes: 1));
      final f2 = await capped.resolvePlayableFile('https://example.test/2.wav');
      now = now.add(const Duration(minutes: 1));
      await capped.resolvePlayableFile('https://example.test/1.wav');
      now = now.add(const Duration(minutes: 1));
      final f3 = await capped.resolvePlayableFile('https://example.test/3.wav');
      expect(f1.existsSync(), isTrue);
      expect(f2.existsSync(), isFalse);
      expect(f3.existsSync(), isTrue);

      final authCtrl = _FakeAuthCtrl(AuthSignedIn(profile: _profile('u1')));
      final container = ProviderContainer(
        overrides: [authCtrlProvider.overrideWith(() => authCtrl)],
      );
      addTearDown(container.dispose);
      await container.read(authCtrlProvider.future);

      container.read(speechDnaAudioCacheProvider);
      final defaultFile =
          File(
              p.join(root.path, '.os_cache', 'speech_dna_audio', 'u1', 'u.wav'),
            )
            ..createSync(recursive: true)
            ..writeAsBytesSync([1, 2, 3]);
      expect(defaultFile.existsSync(), isTrue);

      authCtrl.emitState(const AuthSignedOut());
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(defaultFile.existsSync(), isFalse);
    },
  );

  test(
    'cold-restart sign-out purges both dirs without reading lazy cache providers',
    () async {
      final original = PathProviderPlatform.instance;
      final root = Directory.systemTemp.createTempSync('cold_restart_purge_');
      PathProviderPlatform.instance = TestPathProvider(root.path);
      addTearDown(() {
        PathProviderPlatform.instance = original;
        deleteTempDir(root);
      });

      final craftFile =
          File(
              p.join(
                root.path,
                '.os_cache',
                'craft_cache',
                'prev_user',
                'a.mp3',
              ),
            )
            ..createSync(recursive: true)
            ..writeAsBytesSync([1, 2, 3]);
      final speechFile =
          File(
              p.join(
                root.path,
                '.os_cache',
                'speech_dna_audio',
                'prev_user',
                'b.wav',
              ),
            )
            ..createSync(recursive: true)
            ..writeAsBytesSync([4, 5, 6]);

      final authCtrl = _FakeAuthCtrl(
        AuthSignedIn(profile: _profile('prev_user')),
      );
      final container = ProviderContainer(
        overrides: [authCtrlProvider.overrideWith(() => authCtrl)],
      );
      addTearDown(container.dispose);
      await container.read(authCtrlProvider.future);

      container.read(accountAudioCachePurgeProvider);
      authCtrl.emitState(const AuthSignedOut());
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(craftFile.existsSync(), isFalse);
      expect(speechFile.existsSync(), isFalse);
    },
  );

  test('sign-out during delayed GET discards writes in both caches', () async {
    final root = Directory.systemTemp.createTempSync('inflight_signout_');
    addTearDown(() => deleteTempDir(root));
    final craftDir = Directory(p.join(root.path, 'craft'));
    final speechDir = Directory(p.join(root.path, 'speech'));

    final craftGate = Completer<void>();
    final speechGate = Completer<void>();

    final craftCache = CraftAudioCache(
      httpClient: MockClient((_) async {
        await craftGate.future;
        return http.Response.bytes([1, 2, 3, 4], 200);
      }),
      resolveCacheDir: () async => craftDir,
      accountScope: 'u1',
    );
    final speechCache = SpeechDnaAudioCache(
      httpClient: MockClient((_) async {
        await speechGate.future;
        return http.Response.bytes([5, 6, 7, 8], 200);
      }),
      resolveCacheDir: () async => speechDir,
      accountScope: 'u1',
    );

    final craftFuture = craftCache.getOrDownload(
      'https://example.test/slow.mp3',
    );
    final speechFuture = speechCache.resolvePlayableFile(
      'https://example.test/slow.wav',
    );

    final craftExpectation = expectLater(craftFuture, throwsStateError);
    final speechExpectation = expectLater(speechFuture, throwsStateError);

    await Future<void>.delayed(const Duration(milliseconds: 20));
    craftCache.setAccountScope(null);
    speechCache.setAccountScope(null);
    await craftCache.clear();
    await speechCache.clear();

    craftGate.complete();
    speechGate.complete();

    await craftExpectation;
    await speechExpectation;

    expect(
      craftDir.existsSync()
          ? craftDir.listSync(recursive: true)
          : const <FileSystemEntity>[],
      isEmpty,
    );
    expect(
      speechDir.existsSync()
          ? speechDir.listSync(recursive: true)
          : const <FileSystemEntity>[],
      isEmpty,
    );
  });

  test(
    'oversized single download returns readable temp file and clears on sign-out',
    () async {
      final root = Directory.systemTemp.createTempSync('oversized_cache_');
      addTearDown(() => deleteTempDir(root));
      final craftDir = Directory(p.join(root.path, 'craft'));
      final speechDir = Directory(p.join(root.path, 'speech'));
      final payload = List<int>.filled(32, 7);

      final craftCache = CraftAudioCache(
        httpClient: MockClient((_) async => http.Response.bytes(payload, 200)),
        resolveCacheDir: () async => craftDir,
        maxBytes: 10,
      );
      final speechCache = SpeechDnaAudioCache(
        httpClient: MockClient((_) async => http.Response.bytes(payload, 200)),
        resolveCacheDir: () async => speechDir,
        maxBytes: 10,
      );

      final craftLease = await craftCache.acquireLease(
        'https://example.test/huge.mp3',
      );
      final speechLease = await speechCache.acquirePlayableLease(
        'https://example.test/huge.wav',
      );
      final craftFile = craftLease.file;
      final speechFile = speechLease.file;

      expect(craftFile.existsSync(), isTrue);
      expect(await craftFile.readAsBytes(), payload);
      expect(speechFile.existsSync(), isTrue);
      expect(await speechFile.readAsBytes(), payload);

      await craftCache.clear();
      await speechCache.clear();
      expect(craftFile.existsSync(), isFalse);
      expect(speechFile.existsSync(), isFalse);
    },
  );

  test(
    'A->B switch while A cleanup is paused preserves B files and deletes A files',
    () async {
      final original = PathProviderPlatform.instance;
      final root = Directory.systemTemp.createTempSync('ab_switch_purge_');
      PathProviderPlatform.instance = TestPathProvider(root.path);
      addTearDown(() {
        setActiveDefaultAudioCacheScope(null);
        PathProviderPlatform.instance = original;
        deleteTempDir(root);
      });

      final craftA =
          File(
              p.join(
                root.path,
                '.os_cache',
                'craft_cache',
                'acct_a',
                'old.mp3',
              ),
            )
            ..createSync(recursive: true)
            ..writeAsBytesSync([1, 2, 3]);
      final speechA =
          File(
              p.join(
                root.path,
                '.os_cache',
                'speech_dna_audio',
                'acct_a',
                'old.wav',
              ),
            )
            ..createSync(recursive: true)
            ..writeAsBytesSync([4, 5, 6]);
      final legacyFile =
          File(p.join(root.path, '.os_cache', 'craft_cache', 'legacy.mp3'))
            ..createSync(recursive: true)
            ..writeAsBytesSync([9, 9]);

      setActiveDefaultAudioCacheScope('acct_a');
      final pauseGate = Completer<void>();
      final enteredDelete = Completer<void>();
      final cleanupFuture = clearDefaultAccountAudioCaches(
        beforeDelete: (name) async {
          if (!enteredDelete.isCompleted) {
            enteredDelete.complete();
          }
          await pauseGate.future;
        },
      );

      await enteredDelete.future;
      setActiveDefaultAudioCacheScope('acct_b');
      final craftCache = CraftAudioCache(
        httpClient: MockClient(
          (_) async => http.Response.bytes([7, 8, 9], 200),
        ),
        accountScope: 'acct_b',
      );
      final speechCache = SpeechDnaAudioCache(
        httpClient: MockClient(
          (_) async => http.Response.bytes([6, 7, 8], 200),
        ),
        accountScope: 'acct_b',
      );
      final craftB = await craftCache.getOrDownload(
        'https://example.test/b.mp3',
      );
      final speechB = await speechCache.resolvePlayableFile(
        'https://example.test/b.wav',
      );

      pauseGate.complete();
      await cleanupFuture;

      expect(craftA.existsSync(), isFalse);
      expect(speechA.existsSync(), isFalse);
      expect(legacyFile.existsSync(), isFalse);
      expect(craftB.existsSync(), isTrue);
      expect(await craftB.readAsBytes(), [7, 8, 9]);
      expect(speechB.existsSync(), isTrue);
      expect(await speechB.readAsBytes(), [6, 7, 8]);
    },
  );

  test(
    'concurrent oversized downloads both succeed and remain on disk',
    () async {
      final root = Directory.systemTemp.createTempSync('concurrent_oversized_');
      addTearDown(() => deleteTempDir(root));
      final craftDir = Directory(p.join(root.path, 'craft'));
      final speechDir = Directory(p.join(root.path, 'speech'));
      final firstGate = Completer<void>();
      final secondStarted = Completer<void>();

      final craftCache = CraftAudioCache(
        httpClient: MockClient((req) async {
          if (req.url.path.endsWith('1.mp3')) {
            await firstGate.future;
            return http.Response.bytes(List<int>.filled(32, 1), 200);
          }
          secondStarted.complete();
          return http.Response.bytes(List<int>.filled(32, 2), 200);
        }),
        resolveCacheDir: () async => craftDir,
        maxBytes: 10,
        accountScope: 'u1',
      );
      final speechCache = SpeechDnaAudioCache(
        httpClient: MockClient((req) async {
          if (req.url.path.endsWith('1.wav')) {
            await Future<void>.delayed(const Duration(milliseconds: 20));
            return http.Response.bytes(List<int>.filled(32, 3), 200);
          }
          return http.Response.bytes(List<int>.filled(32, 4), 200);
        }),
        resolveCacheDir: () async => speechDir,
        maxBytes: 10,
        accountScope: 'u1',
      );

      final c1Future = craftCache.acquireLease('https://example.test/1.mp3');
      final c2 = await craftCache.acquireLease('https://example.test/2.mp3');
      await secondStarted.future;
      firstGate.complete();
      final c1 = await c1Future;

      final speechLeases = await Future.wait([
        speechCache.acquirePlayableLease('https://example.test/1.wav'),
        speechCache.acquirePlayableLease('https://example.test/2.wav'),
      ]);

      try {
        expect(c1.file.existsSync(), isTrue);
        expect(c2.file.existsSync(), isTrue);
        expect(c1.file.path, isNot(c2.file.path));
        expect(await c1.file.readAsBytes(), List<int>.filled(32, 1));
        expect(await c2.file.readAsBytes(), List<int>.filled(32, 2));
        expect(speechLeases[0].file.existsSync(), isTrue);
        expect(speechLeases[1].file.existsSync(), isTrue);
        expect(speechLeases[0].file.path, isNot(speechLeases[1].file.path));
      } finally {
        await c1.release();
        await c2.release();
        await speechLeases[0].release();
        await speechLeases[1].release();
      }
      expect(craftCache.activeOversizedFileCount, 0);
      expect(speechCache.activeOversizedFileCount, 0);
    },
  );

  test(
    'cache hit interrupted by account switch during touch does not return old path',
    () async {
      final root = Directory.systemTemp.createTempSync('hit_switch_race_');
      addTearDown(() => deleteTempDir(root));
      final craftDir = Directory(p.join(root.path, 'craft'));
      final speechDir = Directory(p.join(root.path, 'speech'));

      var switchCraftOnTouch = false;
      late final CraftAudioCache craftCache;
      craftCache = CraftAudioCache(
        httpClient: MockClient(
          (_) async => http.Response.bytes([1, 2, 3, 4], 200),
        ),
        resolveCacheDir: () async => craftDir,
        accountScope: 'u1',
        onTouch: (_) async {
          if (switchCraftOnTouch) {
            craftCache.setAccountScope('u2');
          }
        },
      );
      await craftCache.getOrDownload('https://example.test/hit.mp3');
      switchCraftOnTouch = true;
      await expectLater(
        craftCache.getOrDownload('https://example.test/hit.mp3'),
        throwsStateError,
      );

      var switchSpeechOnTouch = false;
      late final SpeechDnaAudioCache speechCache;
      speechCache = SpeechDnaAudioCache(
        httpClient: MockClient(
          (_) async => http.Response.bytes([5, 6, 7, 8], 200),
        ),
        resolveCacheDir: () async => speechDir,
        accountScope: 'u1',
        onTouch: (_) async {
          if (switchSpeechOnTouch) {
            speechCache.setAccountScope('u2');
          }
        },
      );
      await speechCache.resolvePlayableFile('https://example.test/hit.wav');
      switchSpeechOnTouch = true;
      await expectLater(
        speechCache.resolvePlayableFile('https://example.test/hit.wav'),
        throwsStateError,
      );
    },
  );

  test(
    'repeated oversized leases release disk space, preserve concurrent handles, and sweep orphans',
    () async {
      final root = Directory.systemTemp.createTempSync('oversized_leases_');
      addTearDown(() => deleteTempDir(root));
      final craftDir = Directory(p.join(root.path, 'craft'));
      final speechDir = Directory(p.join(root.path, 'speech'));

      final craftOrphan =
          File(
              p.join(craftDir.path, 'u1', kOversizedCacheDirName, 'orphan.mp3'),
            )
            ..createSync(recursive: true)
            ..writeAsBytesSync([9, 9, 9]);
      final speechOrphan =
          File(
              p.join(
                speechDir.path,
                'u1',
                kOversizedCacheDirName,
                'orphan.wav',
              ),
            )
            ..createSync(recursive: true)
            ..writeAsBytesSync([8, 8, 8]);

      final craftGate = Completer<void>();
      final craftCache = CraftAudioCache(
        httpClient: MockClient((req) async {
          if (req.url.path.endsWith('shared.mp3')) {
            await craftGate.future;
          }
          return http.Response.bytes(List<int>.filled(32, 5), 200);
        }),
        resolveCacheDir: () async => craftDir,
        maxBytes: 10,
        accountScope: 'u1',
      );
      final speechCache = SpeechDnaAudioCache(
        httpClient: MockClient(
          (_) async => http.Response.bytes(List<int>.filled(32, 6), 200),
        ),
        resolveCacheDir: () async => speechDir,
        maxBytes: 10,
        accountScope: 'u1',
      );

      for (var i = 0; i < 5; i++) {
        final lease = await craftCache.acquireLease(
          'https://example.test/repeat_$i.mp3',
        );
        expect(lease.file.existsSync(), isTrue);
        await lease.release();
        expect(lease.file.existsSync(), isFalse);

        final speechLease = await speechCache.acquirePlayableLease(
          'https://example.test/repeat_$i.wav',
        );
        expect(speechLease.file.existsSync(), isTrue);
        await speechLease.release();
        expect(speechLease.file.existsSync(), isFalse);
      }

      expect(craftOrphan.existsSync(), isFalse);
      expect(speechOrphan.existsSync(), isFalse);

      final firstShared = craftCache.acquireLease(
        'https://example.test/shared.mp3',
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      final secondShared = craftCache.acquireLease(
        'https://example.test/shared.mp3',
      );
      craftGate.complete();
      final lease1 = await firstShared;
      final lease2 = await secondShared;

      expect(lease1.file.path, lease2.file.path);
      expect(lease1.file.existsSync(), isTrue);

      await lease1.release();
      await lease1.release();
      expect(lease2.file.existsSync(), isTrue);
      expect(await lease2.file.readAsBytes(), List<int>.filled(32, 5));

      await lease2.release();
      expect(lease2.file.existsSync(), isFalse);
    },
  );

  test(
    'session switch during initial dir resolution aborts before any GET or B-scoped write',
    () async {
      final root = Directory.systemTemp.createTempSync('pre_await_switch_');
      addTearDown(() => deleteTempDir(root));
      final craftDir = Directory(p.join(root.path, 'craft'));
      final speechDir = Directory(p.join(root.path, 'speech'));

      final craftDirGate = Completer<void>();
      final craftDirEntered = Completer<void>();
      var craftHttpCalls = 0;
      final craftCache = CraftAudioCache(
        httpClient: MockClient((_) async {
          craftHttpCalls++;
          return http.Response.bytes([1, 2, 3], 200);
        }),
        resolveCacheDir: () async {
          if (!craftDirEntered.isCompleted) {
            craftDirEntered.complete();
            await craftDirGate.future;
          }
          return craftDir;
        },
        accountScope: 'acct_a',
      );

      final craftReq = craftCache.acquireLease('https://example.test/a.mp3');
      final craftExpectation = expectLater(craftReq, throwsStateError);
      await craftDirEntered.future;
      craftCache.setAccountScope('acct_b');
      craftDirGate.complete();
      await craftExpectation;

      expect(craftHttpCalls, 0);
      expect(Directory(p.join(craftDir.path, 'acct_b')).existsSync(), isFalse);

      final speechDirGate = Completer<void>();
      final speechDirEntered = Completer<void>();
      var speechHttpCalls = 0;
      final speechCache = SpeechDnaAudioCache(
        httpClient: MockClient((_) async {
          speechHttpCalls++;
          return http.Response.bytes([4, 5, 6], 200);
        }),
        resolveCacheDir: () async {
          if (!speechDirEntered.isCompleted) {
            speechDirEntered.complete();
            await speechDirGate.future;
          }
          return speechDir;
        },
        accountScope: 'acct_a',
      );

      final speechReq = speechCache.acquirePlayableLease(
        'https://example.test/a.wav',
      );
      final speechExpectation = expectLater(speechReq, throwsStateError);
      await speechDirEntered.future;
      speechCache.setAccountScope('acct_b');
      speechDirGate.complete();
      await speechExpectation;

      expect(speechHttpCalls, 0);
      expect(Directory(p.join(speechDir.path, 'acct_b')).existsSync(), isFalse);
    },
  );

  test(
    'bare-File APIs reject oversized responses without pinning or leaving files',
    () async {
      final root = Directory.systemTemp.createTempSync('bare_oversized_');
      addTearDown(() => deleteTempDir(root));
      final craftDir = Directory(p.join(root.path, 'craft'));
      final speechDir = Directory(p.join(root.path, 'speech'));
      final oversized = List<int>.filled(32, 9);

      final craftCache = CraftAudioCache(
        httpClient: MockClient(
          (_) async => http.Response.bytes(oversized, 200),
        ),
        resolveCacheDir: () async => craftDir,
        maxBytes: 10,
        accountScope: 'u1',
      );
      final speechCache = SpeechDnaAudioCache(
        httpClient: MockClient(
          (_) async => http.Response.bytes(oversized, 200),
        ),
        resolveCacheDir: () async => speechDir,
        maxBytes: 10,
        accountScope: 'u1',
      );

      for (var i = 0; i < 3; i++) {
        await expectLater(
          craftCache.getOrDownload('https://example.test/big_$i.mp3'),
          throwsStateError,
        );
        await expectLater(
          speechCache.resolvePlayableFile('https://example.test/big_$i.wav'),
          throwsStateError,
        );
      }

      expect(craftCache.activeOversizedFileCount, 0);
      expect(speechCache.activeOversizedFileCount, 0);
      expect(craftDir.listSync(recursive: true).whereType<File>(), isEmpty);
      expect(speechDir.listSync(recursive: true).whereType<File>(), isEmpty);
    },
  );

  test(
    'concurrent sweepAbandonedOversizedOnce callers await the same in-flight sweep',
    () async {
      final root = Directory.systemTemp.createTempSync('memoized_sweep_');
      addTearDown(() => deleteTempDir(root));
      final orphan =
          File(p.join(root.path, 'u1', kOversizedCacheDirName, 'stale.part'))
            ..createSync(recursive: true)
            ..writeAsBytesSync([1, 2, 3]);
      final sweepEntered = Completer<void>();
      final sweepGate = Completer<void>();
      var resolveCalls = 0;

      final cache = BoundedDiskCache(
        resolveDir: () async {
          resolveCalls++;
          if (!sweepEntered.isCompleted) {
            sweepEntered.complete();
            await sweepGate.future;
          }
          return root;
        },
        maxBytes: 10,
        maxAge: const Duration(days: 1),
      );

      var secondReturned = false;
      final first = cache.sweepAbandonedOversizedOnce();
      await sweepEntered.future;
      final second = cache.sweepAbandonedOversizedOnce().then((_) {
        secondReturned = true;
      });
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(secondReturned, isFalse);
      expect(resolveCalls, 1);

      sweepGate.complete();
      await Future.wait([first, second]);

      expect(secondReturned, isTrue);
      expect(resolveCalls, 1);
      expect(orphan.existsSync(), isFalse);
    },
  );

  test(
    'concurrent bare-File and lease calls share one flight for normal and oversized responses',
    () async {
      final root = Directory.systemTemp.createTempSync('shared_flight_');
      addTearDown(() => deleteTempDir(root));
      final craftDir = Directory(p.join(root.path, 'craft'));
      final speechDir = Directory(p.join(root.path, 'speech'));
      final normalBytes = List<int>.filled(6, 7);
      final oversizedBytes = List<int>.filled(32, 8);

      final craftGets = <String, int>{};
      final craftGate = Completer<void>();
      final craftCache = CraftAudioCache(
        httpClient: MockClient((req) async {
          final key = req.url.path;
          craftGets[key] = (craftGets[key] ?? 0) + 1;
          await craftGate.future;
          return http.Response.bytes(
            key.contains('big') ? oversizedBytes : normalBytes,
            200,
          );
        }),
        resolveCacheDir: () async => craftDir,
        maxBytes: 10,
        accountScope: 'u1',
      );

      final cNormalBare = craftCache.getOrDownload(
        'https://example.test/norm.mp3',
      );
      final cNormalLease = craftCache.acquireLease(
        'https://example.test/norm.mp3',
      );
      final cBigBare = craftCache.getOrDownload('https://example.test/big.mp3');
      final cBigLease = craftCache.acquireLease('https://example.test/big.mp3');
      final cBigExpect = expectLater(cBigBare, throwsStateError);
      craftGate.complete();

      final normalFile = await cNormalBare;
      final normalLease = await cNormalLease;
      await cBigExpect;
      final bigLease = await cBigLease;

      expect(craftGets['/norm.mp3'], 1);
      expect(craftGets['/big.mp3'], 1);
      expect(normalFile.path, normalLease.file.path);
      expect(await normalFile.readAsBytes(), normalBytes);
      expect(bigLease.file.existsSync(), isTrue);
      expect(await bigLease.file.readAsBytes(), oversizedBytes);
      expect(craftCache.activeOversizedFileCount, 1);
      await bigLease.release();
      expect(bigLease.file.existsSync(), isFalse);
      expect(craftCache.activeOversizedFileCount, 0);

      final speechGets = <String, int>{};
      final speechGate = Completer<void>();
      final speechCache = SpeechDnaAudioCache(
        httpClient: MockClient((req) async {
          final key = req.url.path;
          speechGets[key] = (speechGets[key] ?? 0) + 1;
          await speechGate.future;
          return http.Response.bytes(
            key.contains('big') ? oversizedBytes : normalBytes,
            200,
          );
        }),
        resolveCacheDir: () async => speechDir,
        maxBytes: 10,
        accountScope: 'u1',
      );

      final sNormalLease = speechCache.acquirePlayableLease(
        'https://example.test/norm.wav',
      );
      final sNormalBare = speechCache.resolvePlayableFile(
        'https://example.test/norm.wav',
      );
      final sBigBare = speechCache.resolvePlayableFile(
        'https://example.test/big.wav',
      );
      final sBigLease = speechCache.acquirePlayableLease(
        'https://example.test/big.wav',
      );
      final sBigExpect = expectLater(sBigBare, throwsStateError);
      speechGate.complete();

      final speechNormLease = await sNormalLease;
      final speechNormFile = await sNormalBare;
      await sBigExpect;
      final speechBigLease = await sBigLease;

      expect(speechGets['/norm.wav'], 1);
      expect(speechGets['/big.wav'], 1);
      expect(speechNormFile.path, speechNormLease.file.path);
      expect(await speechNormFile.readAsBytes(), normalBytes);
      expect(speechBigLease.file.existsSync(), isTrue);
      expect(await speechBigLease.file.readAsBytes(), oversizedBytes);
      expect(speechCache.activeOversizedFileCount, 1);
      await speechBigLease.release();
      expect(speechBigLease.file.existsSync(), isFalse);
      expect(speechCache.activeOversizedFileCount, 0);
    },
  );
}
