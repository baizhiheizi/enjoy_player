import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:enjoy_player/core/network/proxy/proxy_config.dart';
import 'package:enjoy_player/core/network/proxy/proxy_http_overrides.dart';
import 'package:enjoy_player/core/network/proxy/proxy_probe.dart';
import 'package:enjoy_player/core/network/proxy/resolved_proxy.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

const _systemProxy = ResolvedProxy(
  http: ProxyEndpoint('127.0.0.1', 7890),
  source: 'scutil',
);

void main() {
  final public = Uri.parse('https://youtubei.googleapis.com/x');

  group('ProxyMode precedence', () {
    test('parse falls back to system', () {
      expect(ProxyMode.parse('manual'), ProxyMode.manual);
      expect(ProxyMode.parse('direct'), ProxyMode.direct);
      expect(ProxyMode.parse('garbage'), ProxyMode.system);
      expect(ProxyMode.parse(null), ProxyMode.system);
    });

    test('manual wins over the system proxy', () async {
      final c = SystemProxyCoordinator(reader: () async => _systemProxy);
      await c.applyConfig(
        const ProxyConfig(mode: ProxyMode.manual, url: 'http://10.0.0.9:8080'),
      );
      expect(c.findProxy(public), 'PROXY 10.0.0.9:8080');
      expect(c.findProxy(Uri.parse('http://localhost:1')), 'DIRECT');
    });

    test('direct ignores the system proxy', () async {
      final c = SystemProxyCoordinator(reader: () async => _systemProxy);
      await c.applyConfig(const ProxyConfig(mode: ProxyMode.direct));
      expect(c.findProxy(public), 'DIRECT');
    });

    test('system mode uses the reader', () async {
      final c = SystemProxyCoordinator(reader: () async => _systemProxy);
      await c.applyConfig(const ProxyConfig());
      expect(c.findProxy(public), 'PROXY 127.0.0.1:7890');
    });

    test(
      'manual with an invalid or https proxy address fails closed for non-loopback',
      () async {
        final c = SystemProxyCoordinator(reader: () async => _systemProxy);
        await c.applyConfig(
          const ProxyConfig(mode: ProxyMode.manual, url: 'socks5://h:1'),
        );
        expect(c.current.blocked, isTrue);
        expect(c.current.isEmpty, isFalse);
        expect(c.findProxy(public), kBlockedProxyDirective);
        expect(c.findProxy(public), isNot('DIRECT'));
        expect(c.findProxy(Uri.parse('http://localhost:1')), 'DIRECT');

        await c.applyConfig(
          const ProxyConfig(
            mode: ProxyMode.manual,
            url: 'https://user:pw@proxy.example:8443',
          ),
        );
        expect(c.current.blocked, isTrue);
        expect(c.findProxy(public), kBlockedProxyDirective);
        expect(c.findProxy(public), isNot('DIRECT'));
        expect(c.transportFailureHint(), contains('only http://'));

        await c.applyConfig(const ProxyConfig(mode: ProxyMode.direct));
        expect(c.current.blocked, isFalse);
        expect(c.findProxy(public), 'DIRECT');
      },
    );

    test('resolved notifies on config change', () async {
      final c = SystemProxyCoordinator(reader: () async => _systemProxy);
      await c.applyConfig(const ProxyConfig());
      var notified = 0;
      c.resolved.addListener(() => notified++);
      await c.applyConfig(const ProxyConfig(mode: ProxyMode.direct));
      expect(notified, 1);
      expect(c.current.source, 'direct');
    });
  });

  group('transportFailureHint', () {
    test('names the mode', () async {
      final c = SystemProxyCoordinator(reader: () async => _systemProxy);
      await c.applyConfig(const ProxyConfig());
      expect(c.transportFailureHint(), contains('127.0.0.1:7890'));
      expect(c.transportFailureHint(), contains('Manual'));
      await c.applyConfig(
        const ProxyConfig(mode: ProxyMode.manual, url: '1.2.3.4:80'),
      );
      expect(c.transportFailureHint(), contains('manual proxy'));
      await c.applyConfig(const ProxyConfig(mode: ProxyMode.direct));
      expect(c.transportFailureHint(), isNull);
    });

    test('system mode without a detected proxy suggests TUN', () async {
      final c = SystemProxyCoordinator(reader: () async => ResolvedProxy.none);
      await c.applyConfig(const ProxyConfig());
      expect(c.transportFailureHint(), contains('TUN'));
    });
  });

  group('probeConnectivity', () {
    test('reports reachable and unreachable targets', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) {
        req.response.statusCode = 204;
        unawaited(req.response.close());
      });
      final dead = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final deadPort = dead.port;
      await dead.close(force: true);
      addTearDown(() async {
        await server.close(force: true);
      });

      final c = SystemProxyCoordinator(reader: () async => ResolvedProxy.none);
      await c.applyConfig(const ProxyConfig(mode: ProxyMode.direct));
      final results = await probeConnectivity(
        coordinator: c,
        clientFactory: () => HttpClient()..findProxy = c.findProxy,
        targets: [
          ProxyProbeTarget(
            label: 'ok',
            uri: Uri.parse('http://127.0.0.1:${server.port}/'),
          ),
          ProxyProbeTarget(
            label: 'dead',
            uri: Uri.parse('http://127.0.0.1:$deadPort/'),
          ),
        ],
      );
      expect(results[0].reachable, isTrue);
      expect(results[0].statusCode, 204);
      expect(results[0].route, 'DIRECT');
      expect(results[1].reachable, isFalse);
      expect(results[1].error, isNotNull);
    });
  });

  group('SystemProxyCoordinator disposal and auth', () {
    test(
      'refresh, applyConfig, start, and repeat dispose are safe no-ops after dispose',
      () {
        fakeAsync((async) {
          var readerCalls = 0;
          final gate = Completer<ResolvedProxy>();
          final c = SystemProxyCoordinator(
            reader: () {
              readerCalls++;
              return gate.future;
            },
            refreshInterval: const Duration(milliseconds: 20),
          );

          final pending = c.refresh();
          c.dispose();
          c.dispose();
          gate.complete(_systemProxy);
          unawaited(pending);
          async.flushMicrotasks();

          expect(c.isDisposed, isTrue);
          expect(readerCalls, 1);
          expect(c.current, ResolvedProxy.none);

          unawaited(c.refresh());
          unawaited(
            c.applyConfig(
              const ProxyConfig(mode: ProxyMode.manual, url: '10.0.0.2:8080'),
            ),
          );
          unawaited(c.start());
          async.elapse(const Duration(milliseconds: 40));

          expect(readerCalls, 1);
          expect(c.current, ResolvedProxy.none);
        });
      },
    );

    test(
      'configureClient authenticates Basic proxy challenge without PAC userInfo',
      () async {
        final seenAuth = <String>[];
        final proxyServer = await HttpServer.bind(
          InternetAddress.loopbackIPv4,
          0,
        );
        addTearDown(() => proxyServer.close(force: true));
        final expectedAuth = 'Basic ${base64Encode(utf8.encode('alice:pw'))}';
        proxyServer.listen((req) async {
          final header = req.headers.value(
            HttpHeaders.proxyAuthorizationHeader,
          );
          if (header != null) seenAuth.add(header);
          if (header != expectedAuth) {
            req.response.statusCode = HttpStatus.proxyAuthenticationRequired;
            req.response.headers.set(
              HttpHeaders.proxyAuthenticateHeader,
              'Basic realm="Enjoy"',
            );
            await req.response.close();
            return;
          }
          req.response.statusCode = HttpStatus.ok;
          req.response.write('ok');
          await req.response.close();
        });

        final c = SystemProxyCoordinator(
          reader: () async => ResolvedProxy.none,
        );
        addTearDown(c.dispose);
        await c.applyConfig(
          ProxyConfig(
            mode: ProxyMode.manual,
            url: 'http://alice:pw@127.0.0.1:${proxyServer.port}',
          ),
        );

        expect(
          c.findProxy(Uri.parse('http://example.com/resource')),
          'PROXY 127.0.0.1:${proxyServer.port}',
        );

        final client = HttpClient();
        addTearDown(() => client.close(force: true));
        c.configureClient(client);
        client.findProxy = (_) => 'PROXY 127.0.0.1:${proxyServer.port}';

        final req = await client.getUrl(
          Uri.parse('http://example.com/resource'),
        );
        final res = await req.close();
        final body = await utf8.decodeStream(res);

        expect(res.statusCode, HttpStatus.ok);
        expect(body, 'ok');
        expect(seenAuth, contains(expectedAuth));
      },
    );

    test(
      'configureClient authenticateProxy refuses duplicate attempts and non-Basic schemes',
      () async {
        final c = SystemProxyCoordinator(
          reader: () async => ResolvedProxy.none,
        );
        addTearDown(c.dispose);
        await c.applyConfig(
          const ProxyConfig(
            mode: ProxyMode.manual,
            url: 'http://alice:wrong@127.0.0.1:8080',
          ),
        );

        final client = HttpClient();
        addTearDown(() => client.close(force: true));
        final auth = c.createProxyAuthenticator(client);

        expect(await auth('127.0.0.1', 8080, 'Digest', 'Enjoy'), isFalse);
        expect(await auth('127.0.0.1', 8080, 'Basic', 'Enjoy'), isTrue);
        expect(await auth('127.0.0.1', 8080, 'Basic', 'Enjoy'), isFalse);
      },
    );
  });
}
