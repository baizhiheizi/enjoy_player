/// Registry for the permanent [PlayerSurfaceHost] viewport target.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Overlay chrome drawn above the native video surface inside the host stack.
typedef PlayerSurfaceOverlayBuilder = Widget Function(BuildContext context);

/// One active viewport that the shell [PlayerSurfaceHost] should follow.
final class PlayerSurfaceAttachment {
  const PlayerSurfaceAttachment({
    required this.id,
    required this.owner,
    required this.offset,
    required this.size,
    this.overlayBuilder,
  });

  final String id;
  final Object owner;
  final Offset offset;
  final Size size;
  final PlayerSurfaceOverlayBuilder? overlayBuilder;
}

/// Keep-alive multi-target registry: retains all mounted targets and publishes
/// the deterministic winner (`vocabularyClip` > `expandedPlayer` >
/// `expandedPlayerLoading`, newest owner wins same-id ties).
class PlayerSurfaceRegistry extends Notifier<PlayerSurfaceAttachment?> {
  final List<PlayerSurfaceAttachment> _targets = <PlayerSurfaceAttachment>[];

  @override
  PlayerSurfaceAttachment? build() {
    _targets.clear();
    return null;
  }

  static int _precedence(String id) => switch (id) {
    PlayerSurfaceIds.vocabularyClip => 2,
    PlayerSurfaceIds.expandedPlayer => 1,
    PlayerSurfaceIds.expandedPlayerLoading => 0,
    _ => 0,
  };

  void attach(PlayerSurfaceAttachment attachment) {
    _targets.removeWhere(
      (entry) =>
          entry.id == attachment.id && identical(entry.owner, attachment.owner),
    );
    _targets.add(attachment);
    _emitWinner();
  }

  /// Refreshes [id]'s registered attachment in place when [owner] matches, or
  /// falls back to [attach] when missing and full geometry is supplied.
  ///
  /// Geometry and overlay arguments default to keeping the stored values, so
  /// passing `overlayBuilder: null` does **not** clear chrome — pass
  /// [clearOverlay] or call [detach] instead.
  void update({
    required String id,
    required Object owner,
    Offset? offset,
    Size? size,
    PlayerSurfaceOverlayBuilder? overlayBuilder,
    bool clearOverlay = false,
  }) {
    final index = _targets.indexWhere(
      (entry) => entry.id == id && identical(entry.owner, owner),
    );
    if (index == -1) {
      if (offset == null || size == null) return;
      attach(
        PlayerSurfaceAttachment(
          id: id,
          owner: owner,
          offset: offset,
          size: size,
          overlayBuilder: clearOverlay ? null : overlayBuilder,
        ),
      );
      return;
    }
    final cur = _targets[index];
    final nextOffset = offset ?? cur.offset;
    final nextSize = size ?? cur.size;
    final nextOverlay = clearOverlay
        ? null
        : (overlayBuilder ?? cur.overlayBuilder);
    if (nextOffset == cur.offset &&
        nextSize == cur.size &&
        identical(nextOverlay, cur.overlayBuilder)) {
      return;
    }
    _targets[index] = PlayerSurfaceAttachment(
      id: cur.id,
      owner: cur.owner,
      offset: nextOffset,
      size: nextSize,
      overlayBuilder: nextOverlay,
    );
    _emitWinner();
  }

  void detach(String id, Object owner) {
    if (!ref.mounted) return;
    final before = _targets.length;
    _targets.removeWhere(
      (entry) => entry.id == id && identical(entry.owner, owner),
    );
    if (_targets.length == before) return;
    _emitWinner();
  }

  PlayerSurfaceAttachment? _resolveWinner() {
    if (_targets.isEmpty) return null;
    var winner = _targets.first;
    var winnerRank = _precedence(winner.id);
    for (var i = 1; i < _targets.length; i++) {
      final candidate = _targets[i];
      final rank = _precedence(candidate.id);
      if (rank >= winnerRank) {
        winner = candidate;
        winnerRank = rank;
      }
    }
    return winner;
  }

  void _emitWinner() {
    final next = _resolveWinner();
    if (_sameAttachment(state, next)) return;
    state = next;
  }

  static bool _sameAttachment(
    PlayerSurfaceAttachment? a,
    PlayerSurfaceAttachment? b,
  ) {
    if (identical(a, b)) return true;
    if (a == null || b == null) return false;
    return a.id == b.id &&
        identical(a.owner, b.owner) &&
        a.offset == b.offset &&
        a.size == b.size &&
        identical(a.overlayBuilder, b.overlayBuilder);
  }
}

final playerSurfaceRegistryProvider =
    NotifierProvider<PlayerSurfaceRegistry, PlayerSurfaceAttachment?>(
      PlayerSurfaceRegistry.new,
    );

/// Stable target ids used across the app.
abstract final class PlayerSurfaceIds {
  static const vocabularyClip = 'vocabulary.clip';
  static const expandedPlayer = 'player.expanded';

  /// YouTube open-in-flight viewport only. Local/URL loading uses
  /// [expandedPlayer] so the media_kit texture is not parked mid-open.
  static const expandedPlayerLoading = 'player.expanded.loading';
}
