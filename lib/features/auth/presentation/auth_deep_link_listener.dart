/// Listens for OAuth PKCE deep-link callbacks and forwards them to [AuthCtrl].
library;

import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/routing/app_router.dart';
import 'package:enjoy_player/core/routing/auth_redirect.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';

final Logger _log = logNamed('auth.deeplink');

class AuthDeepLinkListener extends ConsumerStatefulWidget {
  const AuthDeepLinkListener({
    required this.child,
    this.initialLinkLoader,
    this.linkStream,
    @visibleForTesting this.now,
    super.key,
  });

  final Widget child;

  /// Optional initial deep-link loader; defaults to [AppLinks.getInitialLink].
  final Future<Uri?> Function()? initialLinkLoader;

  /// Optional deep-link stream; defaults to [AppLinks.uriLinkStream].
  final Stream<Uri>? linkStream;
  final DateTime Function()? now;

  @override
  ConsumerState<AuthDeepLinkListener> createState() =>
      _AuthDeepLinkListenerState();
}

class _AuthDeepLinkListenerState extends ConsumerState<AuthDeepLinkListener> {
  static const Duration _dedupeWindow = Duration(seconds: 2);

  AppLinks? _appLinks;
  StreamSubscription<Uri>? _streamSub;
  String? _lastDispatchedUri;
  DateTime? _lastDispatchedAt;

  @override
  void initState() {
    super.initState();
    final usesDefaultLinks =
        widget.initialLinkLoader == null || widget.linkStream == null;
    if (usesDefaultLinks) {
      _appLinks = AppLinks();
    }
    final loadInitial = widget.initialLinkLoader ?? _appLinks!.getInitialLink;
    final stream = widget.linkStream ?? _appLinks!.uriLinkStream;

    unawaited(loadInitial().then(_onUri, onError: _onLinkError));
    _streamSub = stream.listen(_onUri, onError: _onLinkError);
  }

  @override
  void dispose() {
    unawaited(_streamSub?.cancel());
    _streamSub = null;
    super.dispose();
  }

  void _onLinkError(Object error, StackTrace stack) {
    _log.warning('app_links listener failed', error, stack);
  }

  bool _shouldSkipDuplicate(Uri uri) {
    final raw = uri.toString();
    final timestamp = (widget.now ?? DateTime.now)();
    final lastUri = _lastDispatchedUri;
    final lastAt = _lastDispatchedAt;
    if (lastUri == raw &&
        lastAt != null &&
        timestamp.difference(lastAt).abs() < _dedupeWindow) {
      return true;
    }
    _lastDispatchedUri = raw;
    _lastDispatchedAt = timestamp;
    return false;
  }

  Future<void> _onUri(Uri? uri) async {
    if (uri == null || !mounted) return;
    if (_shouldSkipDuplicate(uri)) {
      _log.fine(
        'auth deep link deduplicated (${uri.scheme}://${uri.host}${uri.path})',
      );
      return;
    }
    _log.info(
      'auth deep link received (${uri.scheme}://${uri.host}${uri.path})',
    );
    if (isCheckoutReturnUri(uri)) {
      ref.read(appRouterProvider).go(checkoutReturnTarget(uri));
      return;
    }
    try {
      await ref.read(authCtrlProvider.notifier).handleAuthCallbackUri(uri);
    } on AuthFailure catch (e) {
      _log.warning('auth deep link failed', e);
      if (!mounted) return;
      AppNotice.error(context, e.message);
    } catch (e, st) {
      _log.warning('auth deep link failed', e, st);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
