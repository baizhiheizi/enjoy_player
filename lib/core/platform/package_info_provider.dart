/// Shared provider and loader for platform package metadata.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Loads platform package metadata directly for non-Riverpod callers.
Future<PackageInfo> loadPackageInfo() => PackageInfo.fromPlatform();

/// Cached platform package metadata for Riverpod consumers.
final packageInfoProvider = FutureProvider<PackageInfo>(
  (ref) => loadPackageInfo(),
);
