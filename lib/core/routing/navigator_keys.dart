/// Shared [GlobalKey]s for top-level and shell navigators.
library;

import 'package:material_ui/material_ui.dart';

/// Nested navigator owned by the app shell route (profile pushes, sheets).
final GlobalKey<NavigatorState> enjoyShellNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'shell');
