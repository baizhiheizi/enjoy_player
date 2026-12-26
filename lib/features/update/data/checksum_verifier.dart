/// SHA-256 hex normalization for downloaded update artifacts.
library;

final RegExp _sha256HexPattern = RegExp(r'^[0-9a-f]{64}$');

/// Parses a manifest hex string; returns null when missing/invalid.
String? normalizeSha256Hex(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  final hex = raw.trim().toLowerCase();
  if (!_sha256HexPattern.hasMatch(hex)) return null;
  return hex;
}
