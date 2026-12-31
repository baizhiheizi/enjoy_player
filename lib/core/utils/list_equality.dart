/// Element-wise container equality with `==` semantics — the pure-Dart mirror
/// of foundation's `listEquals` / `setEquals` for files that keep no
/// `package:flutter/` dependency (e.g. `lib/data/db/media_registry.dart`,
/// `lib/core/network/proxy/resolved_proxy.dart`), where a `Set<T>` would
/// otherwise fall back to identity `==` and re-emit on every fresh
/// allocation.
library;

/// Element-wise list equality: identical reference, then length, then
/// per-index `==`.
bool listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Set equality: identical reference, then length, then membership.
bool setEquals<T>(Set<T> a, Set<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  return a.containsAll(b);
}

/// Map equality: identical reference, then length, then key-value `==`.
bool mapEquals<K, V>(Map<K, V> a, Map<K, V> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (final key in a.keys) {
    if (!b.containsKey(key) || b[key] != a[key]) return false;
  }
  return true;
}
