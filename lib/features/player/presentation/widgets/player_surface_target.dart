/// Registers a viewport for the permanent [PlayerSurfaceHost].
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/features/player/application/player_surface_registry.dart';

/// Placeholder slot that reports geometry to [playerSurfaceRegistryProvider].
///
/// The native video surface is painted by [PlayerSurfaceHost] via absolute
/// [Positioned] bounds (not a follower transform — WebView2 DPI, ADR-0057);
/// this widget only reserves space and may show a poster/loading placeholder
/// underneath.
class PlayerSurfaceTarget extends ConsumerStatefulWidget {
  const PlayerSurfaceTarget({
    required this.id,
    required this.child,
    this.overlayBuilder,
    this.enabled = true,
    super.key,
  });

  final String id;

  /// Content behind the portal surface (poster / loading skeleton).
  final Widget child;

  /// Chrome drawn above the native surface inside the host stack.
  final PlayerSurfaceOverlayBuilder? overlayBuilder;

  /// When false, detaches so the host parks (or hides) the surface.
  final bool enabled;

  @override
  ConsumerState<PlayerSurfaceTarget> createState() =>
      _PlayerSurfaceTargetState();
}

class _PlayerSurfaceTargetState extends ConsumerState<PlayerSurfaceTarget> {
  final Object _owner = Object();
  late final PlayerSurfaceRegistry _registry;

  @override
  void initState() {
    super.initState();
    _registry = ref.read(playerSurfaceRegistryProvider.notifier);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _sync();
      WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
    });
  }

  @override
  void didUpdateWidget(covariant PlayerSurfaceTarget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id ||
        oldWidget.enabled != widget.enabled ||
        oldWidget.overlayBuilder != widget.overlayBuilder) {
      if (oldWidget.id != widget.id || !widget.enabled) {
        _lastOffset = null;
        _lastSize = null;
        final oldId = oldWidget.id;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          try {
            _registry.detach(oldId, _owner);
          } on Object {} // ignore: empty_catches
        });
      }
      WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
    }
  }

  @override
  void dispose() {
    final id = widget.id;
    final owner = _owner;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        _registry.detach(id, owner);
      } on Object {} // ignore: empty_catches
    });
    super.dispose();
  }

  Offset? _lastOffset;
  Size? _lastSize;

  void _sync() {
    if (!mounted || !widget.enabled) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final size = box.size;
    if (size.width <= 0 || size.height <= 0) return;
    final offset = box.localToGlobal(Offset.zero);

    final cur = ref.read(playerSurfaceRegistryProvider);
    final isOwnedByMe =
        cur != null && cur.id == widget.id && identical(cur.owner, _owner);
    final geometryUnchanged = _lastOffset == offset && _lastSize == size;

    if (isOwnedByMe) {
      if (geometryUnchanged &&
          identical(cur.overlayBuilder, widget.overlayBuilder)) {
        return;
      }
    } else if (cur != null && cur.id != widget.id && geometryUnchanged) {
      return;
    }
    _lastOffset = offset;
    _lastSize = size;

    if (!isOwnedByMe) {
      _registry.attach(
        PlayerSurfaceAttachment(
          id: widget.id,
          owner: _owner,
          offset: offset,
          size: size,
          overlayBuilder: widget.overlayBuilder,
        ),
      );
    } else {
      _registry.update(
        id: widget.id,
        owner: _owner,
        offset: offset,
        size: size,
        overlayBuilder: widget.overlayBuilder,
        clearOverlay: widget.overlayBuilder == null,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return _GeometryProbe(
      onGeometryPossiblyChanged: _sync,
      child: widget.child,
    );
  }
}

/// Reports after layout **and** paint so ancestor transforms (route fade/slide,
/// [Transform.translate]) update the host even when size is unchanged.
///
/// [SizeChangedLayoutNotifier] only fires on size changes, so a first attach
/// that captured a stale offset — or a later move of the target — left the
/// media_kit texture parked/misaligned until the transcript splitter resized
/// the column.
class _GeometryProbe extends SingleChildRenderObjectWidget {
  const _GeometryProbe({
    required this.onGeometryPossiblyChanged,
    required super.child,
  });

  final VoidCallback onGeometryPossiblyChanged;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderGeometryProbe(onGeometryPossiblyChanged);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderGeometryProbe renderObject,
  ) {
    renderObject.onGeometryPossiblyChanged = onGeometryPossiblyChanged;
  }
}

class _RenderGeometryProbe extends RenderProxyBox {
  _RenderGeometryProbe(this.onGeometryPossiblyChanged);

  VoidCallback onGeometryPossiblyChanged;
  bool _scheduled = false;
  Offset? _lastGlobalOffset;
  Size? _lastSize;

  void _schedule() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!attached) return;
      onGeometryPossiblyChanged();
    });
  }

  @override
  void performLayout() {
    super.performLayout();
    _lastSize = size;
    _schedule();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (hasSize) {
      final globalOffset = localToGlobal(Offset.zero);
      if (globalOffset != _lastGlobalOffset || size != _lastSize) {
        _lastGlobalOffset = globalOffset;
        _lastSize = size;
        _schedule();
      }
    }
    super.paint(context, offset);
  }
}
