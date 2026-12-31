/// Shared provider and loader for platform package metadata.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Loads platform package metadata directly without caching.
///
/// Use this in non-Riverpod code and retryable flows so a transient
/// platform-channel error is not cached as an [AsyncError].
Future<PackageInfo> loadPackageInfo() => PackageInfo.fromPlatform();

/// Cached platform package metadata for UI consumers.
///
/// Call `ref.invalidate(packageInfoProvider)` before retrying if an earlier
/// read failed transiently.
final packageInfoProvider = FutureProvider<PackageInfo>(
  (ref) => loadPackageInfo(),
);
