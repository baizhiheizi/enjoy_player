/// Redacts sensitive substrings before emitting or persisting log lines.
library;

import 'package:path/path.dart' as p;

final RegExp _authorizationHeader = RegExp(
  r'Authorization:\s*Bearer\s+\S+',
  caseSensitive: false,
);

final RegExp _bearerToken = RegExp(
  r'Bearer\s+[A-Za-z0-9\-._~+/]+=*',
  caseSensitive: false,
);

final RegExp _urlUserInfo = RegExp(
  r'(://|PROXY\s+)([^\s:@/]+:[^\s@/]+)@',
  caseSensitive: false,
);

final RegExp _bareProxyCreds = RegExp(
  r'(?<![A-Za-z0-9:/])([A-Za-z0-9._%+\-]+):([^\s@/\\]+)@(?=(?:\[[0-9a-fA-F:]+\]|[A-Za-z0-9.\-]+):\d+)',
);

final RegExp _querySecret = RegExp(
  r'([?&](?:key|token|code|access_token|refresh_token)=)[^&#\s]+',
  caseSensitive: false,
);

final RegExp _secretHeaderOrField = RegExp(
  r'''(?<![A-Za-z0-9_])((?:x-api-key|ocp-apim-subscription-key|api-key|api_key|access_token|refresh_token)["']?\s*[:=]\s*["']?)[^\s"',;&}]+''',
  caseSensitive: false,
);

final RegExp _cookiePair = RegExp(
  r'(LOGIN_INFO|SID|SAPISID|HSID|SSID|APISID|__Secure-[A-Za-z0-9_-]+)=[^;\s]+',
);

final RegExp _jwt = RegExp(
  r'\beyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+',
);

final RegExp _tokenPrefix = RegExp(
  r'\b(?:sk-ant-[A-Za-z0-9\-_]+|sk-[A-Za-z0-9\-_]{6,}|AIza[A-Za-z0-9\-_]{10,})',
);

final RegExp _email = RegExp(
  r'\b[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}\b',
);

final RegExp _windowsAbsPath = RegExp(
  r'[A-Za-z]:\\(?:[^\\:*?"<>|\r\n]+\\)*[^\\:*?"<>|\r\n]+',
);

final RegExp _posixAbsPath = RegExp(
  r'/(?:Users|home|tmp|var|opt)/(?:[^:;,"]+/)*[^:;,"]+',
);

/// Returns [line] with tokens, credentials, secrets, emails, and long absolute paths redacted.
String redactLogLine(String line) {
  var out = line;
  out = out.replaceAll(_bearerToken, 'Bearer [REDACTED]');
  out = out.replaceAll(_authorizationHeader, 'Authorization: [REDACTED]');
  out = out.replaceAllMapped(_urlUserInfo, (m) => '${m.group(1)}[REDACTED]@');
  out = out.replaceAll(_bareProxyCreds, '[REDACTED]@');
  out = out.replaceAllMapped(_querySecret, (m) => '${m.group(1)}[REDACTED]');
  out = out.replaceAllMapped(
    _secretHeaderOrField,
    (m) => '${m.group(1)}[REDACTED]',
  );
  out = out.replaceAllMapped(_cookiePair, (m) => '${m.group(1)}=[REDACTED]');
  out = out.replaceAll(_jwt, '[REDACTED]');
  out = out.replaceAll(_tokenPrefix, '[REDACTED]');
  out = out.replaceAll(_email, '[REDACTED]');
  out = _redactAbsolutePaths(out);
  return out;
}

String _redactAbsolutePaths(String line) {
  String shorten(String path) {
    if (path.length <= 48) return path;
    final normalized = path.replaceAll(r'\', '/');
    return '.../${p.basename(normalized)}';
  }

  return line
      .replaceAllMapped(_windowsAbsPath, (m) => shorten(m[0]!))
      .replaceAllMapped(_posixAbsPath, (m) => shorten(m[0]!));
}
