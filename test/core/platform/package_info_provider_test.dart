import 'package:enjoy_player/core/platform/package_info_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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
}
