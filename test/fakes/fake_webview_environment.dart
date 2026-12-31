import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// Inert [WebViewEnvironment] double for gate and bootstrap tests.
class FakeWebViewEnvironment implements WebViewEnvironment {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
