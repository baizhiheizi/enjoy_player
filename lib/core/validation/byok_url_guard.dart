import 'dart:io';
import 'dart:typed_data';

/// HTTPS-only URL guard for BYOK base URLs (no localhost / private / special-use IPs).
bool isByokBaseUrlAllowed(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return false;

  final uri = Uri.tryParse(trimmed);
  if (uri == null || !uri.hasScheme || !uri.hasAuthority) return false;
  if (uri.scheme.toLowerCase() != 'https') return false;

  final rawHost = uri.host.toLowerCase();
  if (rawHost.isEmpty || rawHost.contains('%')) return false;

  final host = rawHost.startsWith('[') && rawHost.endsWith(']')
      ? rawHost.substring(1, rawHost.length - 1)
      : rawHost;
  final bareHost = host.endsWith('.')
      ? host.substring(0, host.length - 1)
      : host;
  if (bareHost.isEmpty ||
      bareHost == 'localhost' ||
      bareHost.endsWith('.localhost')) {
    return false;
  }

  final address = InternetAddress.tryParse(host);
  if (address != null) {
    if (address.type == InternetAddressType.IPv4) {
      return !_isBlockedIpv4(address.rawAddress);
    }
    if (address.type == InternetAddressType.IPv6) {
      return !_isBlockedIpv6(address.rawAddress);
    }
  }

  return true;
}

bool _isBlockedIpv4(Uint8List raw) {
  if (raw.length != 4) return false;
  final b0 = raw[0];
  final b1 = raw[1];

  if (b0 == 0) return true;
  if (b0 == 10) return true;
  if (b0 == 100 && b1 >= 64 && b1 <= 127) return true;
  if (b0 == 127) return true;
  if (b0 == 169 && b1 == 254) return true;
  if (b0 == 172 && b1 >= 16 && b1 <= 31) return true;
  if (b0 == 192 && b1 == 168) return true;

  return false;
}

bool _isBlockedIpv6(Uint8List raw) {
  if (raw.length != 16) return false;

  var allZeroPrefix = true;
  for (var i = 0; i < 15; i++) {
    if (raw[i] != 0) {
      allZeroPrefix = false;
      break;
    }
  }
  if (allZeroPrefix && (raw[15] == 0 || raw[15] == 1)) {
    return true;
  }

  var isIpv4Mapped = true;
  for (var i = 0; i < 10; i++) {
    if (raw[i] != 0) {
      isIpv4Mapped = false;
      break;
    }
  }
  if (isIpv4Mapped && raw[10] == 0xff && raw[11] == 0xff) {
    return _isBlockedIpv4(raw.sublist(12, 16));
  }

  if ((raw[0] & 0xfe) == 0xfc) return true;
  if (raw[0] == 0xfe && (raw[1] & 0xc0) == 0x80) return true;

  return false;
}
