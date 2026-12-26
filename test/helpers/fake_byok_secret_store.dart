import 'package:enjoy_player/data/api/byok_secret_store.dart';
import 'package:enjoy_player/features/ai/domain/modality_kind.dart';

/// In-memory [ByokSecretStoreBase] test double.
class FakeByokSecretStore implements ByokSecretStoreBase {
  FakeByokSecretStore([Map<ModalityKind, String>? initial])
    : _keys = Map<ModalityKind, String>.from(initial ?? const {}),
      _fixed = false,
      _fixedKey = null;

  /// Returns [apiKey] for every modality and ignores writes and deletes.
  FakeByokSecretStore.fixed(String? apiKey)
    : _keys = <ModalityKind, String>{},
      _fixed = true,
      _fixedKey = apiKey;

  final Map<ModalityKind, String> _keys;
  final bool _fixed;
  final String? _fixedKey;

  @override
  Future<void> deleteApiKey(ModalityKind modality) async {
    if (_fixed) return;
    _keys.remove(modality);
  }

  @override
  Future<bool> hasApiKey(ModalityKind modality) async {
    final value = _fixed ? _fixedKey : _keys[modality];
    return value != null && value.isNotEmpty;
  }

  @override
  Future<String?> readApiKey(ModalityKind modality) async =>
      _fixed ? _fixedKey : _keys[modality];

  @override
  Future<void> writeApiKey(ModalityKind modality, String apiKey) async {
    if (_fixed) return;
    _keys[modality] = apiKey;
  }
}
