// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'account_session_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Whether the session is signed in, leaf-scoped off [AuthCtrl] so
/// profile refreshes (credits, avatar, name) do not rebuild consumers —
/// one definition of the projection instead of a `select` per call site
/// (issue #827 C1).

@ProviderFor(authIsSignedIn)
final authIsSignedInProvider = AuthIsSignedInProvider._();

/// Whether the session is signed in, leaf-scoped off [AuthCtrl] so
/// profile refreshes (credits, avatar, name) do not rebuild consumers —
/// one definition of the projection instead of a `select` per call site
/// (issue #827 C1).

final class AuthIsSignedInProvider extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// Whether the session is signed in, leaf-scoped off [AuthCtrl] so
  /// profile refreshes (credits, avatar, name) do not rebuild consumers —
  /// one definition of the projection instead of a `select` per call site
  /// (issue #827 C1).
  AuthIsSignedInProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'authIsSignedInProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$authIsSignedInHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return authIsSignedIn(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$authIsSignedInHash() => r'92c39b4b6007b1ac44c75c2536b811c850b256b1';

@ProviderFor(AccountSessionCtrl)
final accountSessionCtrlProvider = AccountSessionCtrlProvider._();

final class AccountSessionCtrlProvider
    extends $NotifierProvider<AccountSessionCtrl, AccountSession> {
  AccountSessionCtrlProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'accountSessionCtrlProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$accountSessionCtrlHash();

  @$internal
  @override
  AccountSessionCtrl create() => AccountSessionCtrl();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AccountSession value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AccountSession>(value),
    );
  }
}

String _$accountSessionCtrlHash() =>
    r'4a69be9e92274f635e517730becb13e4df1b8bd4';

abstract class _$AccountSessionCtrl extends $Notifier<AccountSession> {
  AccountSession build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AccountSession, AccountSession>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AccountSession, AccountSession>,
              AccountSession,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
