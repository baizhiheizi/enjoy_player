import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/core/network/proxy/proxy_config.dart';
import 'package:enjoy_player/core/network/proxy/proxy_providers.dart';
import 'package:enjoy_player/core/network/proxy/proxy_http_overrides.dart';
import 'package:enjoy_player/core/network/proxy/resolved_proxy.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/settings_keys.dart';

class _CountingSettingsDao extends SettingsDao {
  _CountingSettingsDao(super.db);

  int getValueCalls = 0;
  int readSettingsCalls = 0;
  bool failNextUrlWrite = false;

  @override
  Future<String?> getValue(String key) async {
    getValueCalls++;
    return super.getValue(key);
  }

  @override
  Future<Map<String, T>> readSettings<T>(List<SettingKey<T>> keys) async {
    readSettingsCalls++;
    return super.readSettings(keys);
  }

  @override
  Future<void> writeSetting<T>(SettingKey<T> key, T value) async {
    if (failNextUrlWrite && key == SettingsKeys.networkProxyUrl) {
      failNextUrlWrite = false;
      throw StateError('simulated SQLite write failure');
    }
    return super.writeSetting(key, value);
  }
}

class _CountingDatabase extends AppDatabase {
  _CountingDatabase() : super(executor: NativeDatabase.memory());

  late final _CountingSettingsDao countingSettingsDao = _CountingSettingsDao(
    this as AppDatabase,
  );

  @override
  SettingsDao get settingsDao => countingSettingsDao;
}

class _InMemoryProxyCredentialStore implements ProxyCredentialStoreBase {
  StoredProxyCredentials? value;

  @override
  Future<void> deleteCredentials() async {
    value = null;
  }

  @override
  Future<StoredProxyCredentials?> readCredentials() async => value;

  @override
  Future<void> writeCredentials(StoredProxyCredentials credentials) async {
    value = credentials;
  }
}

ProviderContainer _container(
  AppDatabase db, {
  ProxyCredentialStoreBase? credentialStore,
}) => ProviderContainer(
  overrides: [
    deviceGlobalAppDatabaseProvider.overrideWithValue(db),
    proxyCredentialStoreProvider.overrideWithValue(
      credentialStore ?? _InMemoryProxyCredentialStore(),
    ),
    systemProxyCoordinatorProvider.overrideWith(
      (ref) => SystemProxyCoordinator(reader: () async => ResolvedProxy.none),
    ),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('NetworkProxySettings batched build', () {
    late _CountingDatabase db;

    setUp(() {
      db = _CountingDatabase();
    });

    tearDown(() async {
      await db.close();
    });

    test('missing rows resolve to the declared defaults', () async {
      final c = _container(db);
      addTearDown(c.dispose);
      final config = await c.read(networkProxySettingsProvider.future);
      expect(config.mode, ProxyMode.system);
      expect(config.url, '');
    });

    test('stored rows resolve to the stored values in one query', () async {
      await db.settingsDao.setValue(
        SettingsKeys.networkProxyMode.name,
        'manual',
      );
      await db.settingsDao.setValue(
        SettingsKeys.networkProxyUrl.name,
        'http://127.0.0.1:7890',
      );
      final c = _container(db);
      addTearDown(c.dispose);
      final config = await c.read(networkProxySettingsProvider.future);
      expect(config.mode, ProxyMode.manual);
      expect(config.url, 'http://127.0.0.1:7890');
      expect(db.countingSettingsDao.readSettingsCalls, 1);
      expect(db.countingSettingsDao.getValueCalls, 0);
    });

    test('save round-trips through the batched build', () async {
      final c = _container(db);
      addTearDown(c.dispose);
      await c
          .read(networkProxySettingsProvider.notifier)
          .save(const ProxyConfig(mode: ProxyMode.direct, url: ''));
      final config = await c.read(networkProxySettingsProvider.future);
      expect(config.mode, ProxyMode.direct);
      expect(db.countingSettingsDao.readSettingsCalls, 1);
    });

    test(
      'save stores proxy credentials in secure storage and strips SQLite',
      () async {
        final creds = _InMemoryProxyCredentialStore();
        final c = _container(db, credentialStore: creds);
        addTearDown(c.dispose);
        await c
            .read(networkProxySettingsProvider.notifier)
            .save(
              const ProxyConfig(
                mode: ProxyMode.manual,
                url: 'http://alice:pw@proxy.example:8080',
              ),
            );

        final storedUrl = await db.settingsDao.readSetting(
          SettingsKeys.networkProxyUrl,
        );
        expect(storedUrl, 'http://proxy.example:8080');
        expect(
          creds.value,
          const StoredProxyCredentials(
            endpoint: 'http://proxy.example:8080',
            userInfo: 'alice:pw',
          ),
        );

        final reloaded = _container(db, credentialStore: creds);
        addTearDown(reloaded.dispose);
        final config = await reloaded.read(networkProxySettingsProvider.future);
        expect(config.url, 'http://alice:pw@proxy.example:8080');

        await reloaded
            .read(networkProxySettingsProvider.notifier)
            .save(
              const ProxyConfig(
                mode: ProxyMode.manual,
                url: 'http://proxy.example:8080',
              ),
            );
        expect(creds.value, isNull);
      },
    );

    test(
      'build rejects credentials bound to a different endpoint after interrupted save',
      () async {
        final creds = _InMemoryProxyCredentialStore();
        final c = _container(db, credentialStore: creds);
        addTearDown(c.dispose);
        await c
            .read(networkProxySettingsProvider.notifier)
            .save(
              const ProxyConfig(
                mode: ProxyMode.manual,
                url: 'http://alice:old@proxy-a.example:8080',
              ),
            );

        db.countingSettingsDao.failNextUrlWrite = true;
        await expectLater(
          () => c
              .read(networkProxySettingsProvider.notifier)
              .save(
                const ProxyConfig(
                  mode: ProxyMode.manual,
                  url: 'http://bob:new@proxy-b.example:8080',
                ),
              ),
          throwsStateError,
        );

        final reloaded = _container(db, credentialStore: creds);
        addTearDown(reloaded.dispose);
        final config = await reloaded.read(networkProxySettingsProvider.future);
        expect(config.url, 'http://proxy-a.example:8080');
        expect(config.url, isNot(contains('bob:new')));
      },
    );

    test(
      'build migrates legacy plaintext SQLite proxy credentials to secure storage',
      () async {
        await db.settingsDao.setValue(
          SettingsKeys.networkProxyMode.name,
          'manual',
        );
        await db.settingsDao.setValue(
          SettingsKeys.networkProxyUrl.name,
          'http://bob:secret@proxy.example:3128',
        );
        final creds = _InMemoryProxyCredentialStore();
        final c = _container(db, credentialStore: creds);
        addTearDown(c.dispose);

        final config = await c.read(networkProxySettingsProvider.future);
        expect(config.url, 'http://bob:secret@proxy.example:3128');
        expect(
          creds.value,
          const StoredProxyCredentials(
            endpoint: 'http://proxy.example:3128',
            userInfo: 'bob:secret',
          ),
        );
        expect(
          await db.settingsDao.readSetting(SettingsKeys.networkProxyUrl),
          'http://proxy.example:3128',
        );
      },
    );

    test(
      'persisted https manual proxy fails closed until updated to http or direct',
      () async {
        await db.settingsDao.setValue(
          SettingsKeys.networkProxyMode.name,
          'manual',
        );
        await db.settingsDao.setValue(
          SettingsKeys.networkProxyUrl.name,
          'https://alice:pw@proxy.example:8443',
        );
        final creds = _InMemoryProxyCredentialStore();
        final coordinator = SystemProxyCoordinator(
          reader: () async => ResolvedProxy.none,
        );
        final c = ProviderContainer(
          overrides: [
            deviceGlobalAppDatabaseProvider.overrideWithValue(db),
            proxyCredentialStoreProvider.overrideWithValue(creds),
            systemProxyCoordinatorProvider.overrideWithValue(coordinator),
          ],
        );
        addTearDown(c.dispose);

        await c.read(networkProxySettingsProvider.future);
        expect(coordinator.current.blocked, isTrue);
        expect(
          coordinator.findProxy(Uri.parse('https://example.com/data')),
          kBlockedProxyDirective,
        );
        expect(
          coordinator.findProxy(Uri.parse('https://example.com/data')),
          isNot('DIRECT'),
        );
        expect(
          coordinator.findProxy(Uri.parse('http://localhost:8080/health')),
          'DIRECT',
        );
        expect(creds.value, isNull);
        expect(
          await db.settingsDao.readSetting(SettingsKeys.networkProxyUrl),
          'https://proxy.example:8443',
        );

        await c
            .read(networkProxySettingsProvider.notifier)
            .save(
              const ProxyConfig(
                mode: ProxyMode.manual,
                url: 'http://proxy.example:8080',
              ),
            );
        expect(coordinator.current.blocked, isFalse);
        expect(
          coordinator.findProxy(Uri.parse('https://example.com/data')),
          'PROXY proxy.example:8080',
        );
      },
    );
  });

  test(
    'proxy settings read A/B (local only)',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      await db.settingsDao.setValue(
        SettingsKeys.networkProxyMode.name,
        'manual',
      );
      await db.settingsDao.setValue(
        SettingsKeys.networkProxyUrl.name,
        'http://127.0.0.1:7890',
      );
      final dao = db.settingsDao;
      final mode =
          Platform.environment['PROXY_SETTINGS_BENCH_MODE'] ?? 'batched';
      final pass = mode == 'legacy'
          ? () async {
              var sink = 0;
              for (var i = 0; i < _kReadsPerPass; i++) {
                final modeRaw = await dao.readSetting(
                  SettingsKeys.networkProxyMode,
                );
                final urlRaw = await dao.readSetting(
                  SettingsKeys.networkProxyUrl,
                );
                sink += modeRaw.length + urlRaw.length;
              }
              _benchSink = sink;
            }
          : () async {
              var sink = 0;
              for (var i = 0; i < _kReadsPerPass; i++) {
                final values = await dao.readSettings(<SettingKey<String>>[
                  SettingsKeys.networkProxyMode,
                  SettingsKeys.networkProxyUrl,
                ]);
                sink +=
                    values[SettingsKeys.networkProxyMode.name]!.length +
                    values[SettingsKeys.networkProxyUrl.name]!.length;
              }
              _benchSink = sink;
            };

      final medians = <double>[];
      for (var round = 0; round < _kRounds; round++) {
        for (var i = 0; i < _kWarmupPasses; i++) {
          await pass();
        }
        final samples = <double>[];
        for (var i = 0; i < _kSamples; i++) {
          final sw = Stopwatch()..start();
          await pass();
          sw.stop();
          samples.add(sw.elapsedMicroseconds / 1000);
        }
        samples.sort();
        medians.add(samples[samples.length ~/ 2]);
      }

      // ignore: avoid_print
      print(
        'proxy settings bench ($mode): '
        '${medians.map((m) => m.toStringAsFixed(3)).join("/")} ms/pass '
        'sink=$_benchSink',
      );
      expect(medians, isNotEmpty);
    },
    tags: 'perf',
    skip: 'Local-only microbenchmark; run with --run-skipped.',
  );
}

const int _kReadsPerPass = 100;
const int _kWarmupPasses = 50;
const int _kSamples = 20;
const int _kRounds = 3;

int _benchSink = 0;
