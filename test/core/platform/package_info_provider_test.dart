import 'package:drift/native.dart';
import 'package:enjoy_player/core/platform/package_info_provider.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/update/application/update_controller.dart';
import 'package:enjoy_player/features/update/application/update_providers.dart';
import 'package:enjoy_player/features/update/application/update_strategy.dart';
import 'package:enjoy_player/features/update/domain/update_types.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

const _packageInfoChannel = MethodChannel(
  'dev.fluttercommunity.plus/package_info',
);

final class _UpToDateStrategy implements UpdateStrategy {
  int checks = 0;

  @override
  Future<UpdateCheckResult> checkForUpdate({
    required String currentVersion,
    String? snoozedVersion,
    DateTime? snoozeUntil,
  }) async {
    checks++;
    return const UpdateCheckResult.upToDate();
  }

  @override
  Stream<UpdateInstallProgress> applyUpdate(AppRelease release) =>
      const Stream.empty();

  @override
  Future<void> cancelUpdate() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'UpdateCtrl retries after transient PackageInfo platform failure',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final strategy = _UpToDateStrategy();

      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var attempts = 0;
      messenger.setMockMethodCallHandler(_packageInfoChannel, (call) async {
        attempts++;
        if (attempts == 1) {
          throw PlatformException(code: 'temp', message: 'transient error');
        }
        return <String, dynamic>{
          'appName': 'Enjoy Player',
          'packageName': 'com.enjoy.player.test',
          'version': '2.0.0',
          'buildNumber': '7',
          'buildSignature': 'sig',
        };
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(_packageInfoChannel, null),
      );

      final container = ProviderContainer(
        overrides: [
          deviceGlobalAppDatabaseProvider.overrideWithValue(db),
          updateStrategyProvider.overrideWithValue(strategy),
        ],
      );
      addTearDown(container.dispose);

      final first = await container
          .read(updateCtrlProvider.notifier)
          .checkForUpdatesManual();
      expect(first.errorMessage, isNotNull);
      expect(strategy.checks, 0);

      final second = await container
          .read(updateCtrlProvider.notifier)
          .checkForUpdatesManual();
      expect(second.errorMessage, isNull);
      expect(strategy.checks, 1);
      expect(attempts, 2);
    },
  );

  group('cached packageInfoProvider', () {
    setUp(() {
      PackageInfo.setMockInitialValues(
        appName: 'Enjoy Player',
        packageName: 'com.enjoy.player.test',
        version: '1.2.3',
        buildNumber: '42',
        buildSignature: 'sig',
      );
    });

    test('loadPackageInfo returns platform metadata', () async {
      final info = await loadPackageInfo();
      expect(info.version, '1.2.3');
      expect(info.buildNumber, '42');
      expect(info.packageName, 'com.enjoy.player.test');
    });

    test('packageInfoProvider caches metadata per ProviderContainer', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final first = await container.read(packageInfoProvider.future);
      PackageInfo.setMockInitialValues(
        appName: 'Enjoy Player',
        packageName: 'com.enjoy.player.other',
        version: '9.9.9',
        buildNumber: '99',
        buildSignature: 'other',
      );
      final second = await container.read(packageInfoProvider.future);

      expect(first.version, '1.2.3');
      expect(identical(first, second), isTrue);
      expect(second.version, '1.2.3');
    });
  });
}
