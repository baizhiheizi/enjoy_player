/// Shared provider-read tear-off type for hotkey and action helpers.
library;

import 'package:riverpod_annotation/riverpod_annotation.dart'
    show ProviderListenable;

/// Provider-read capability shared by `WidgetRef` and `ProviderContainer`:
/// both expose a `read` with this shape, so one context type serves mounted
/// listeners and unit tests.
typedef HotkeyRead = T Function<T>(ProviderListenable<T> provider);
