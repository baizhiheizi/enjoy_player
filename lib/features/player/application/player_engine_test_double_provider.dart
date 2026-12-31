/// Optional [PlayerEngine] injected by tests (non-null replaces internal playback engine).
library;

import 'package:enjoy_player/features/player/application/player_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final playerEngineTestDoubleProvider = Provider<PlayerEngine?>((ref) => null);
