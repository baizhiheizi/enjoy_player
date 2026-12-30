/// Idempotent lazy initializer for `media_kit`.
library;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:media_kit/media_kit.dart' as mk;

bool _initialized = false;
void Function()? _initializerOverride;

/// Ensures `media_kit` is initialized once per process.
///
/// Safe to call repeatedly before allocating a native player. If the
/// initializer throws, the initialized latch stays unset so a subsequent call
/// can retry.
void ensureMediaKitInitialized() {
  if (_initialized) return;
  final initializer = _initializerOverride ?? mk.MediaKit.ensureInitialized;
  initializer();
  _initialized = true;
}

@visibleForTesting
bool get isMediaKitInitializedForTesting => _initialized;

@visibleForTesting
void setMediaKitInitializerForTesting(void Function()? initializer) {
  _initializerOverride = initializer;
}

@visibleForTesting
void resetMediaKitInitializationForTesting() {
  _initialized = false;
}
