/// media_kit half of the surface host slot: the letterboxed [Video] stage.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';

import 'package:enjoy_player/features/player/application/engines/media_kit/media_kit_player_engine.dart';
import 'package:enjoy_player/features/player/application/player_engine_constants.dart';

/// Video stage mounted for a [MediaKitPlayerEngine].
///
/// Moved out of the engine (issue #664): an application service must not build
/// widgets. The engine only publishes the non-widget inputs this stage reads —
/// [MediaKitPlayerEngine.nativeBackendAllowed] (plus its listenable, below)
/// and [MediaKitPlayerEngine.videoController].
class MediaKitVideoStage extends StatefulWidget {
  const MediaKitVideoStage({
    super.key,
    required this.engine,
    required this.maxWidth,
    required this.maxHeight,
  });

  final MediaKitPlayerEngine engine;
  final double maxWidth;
  final double maxHeight;

  @override
  State<MediaKitVideoStage> createState() => _MediaKitStageGateState();
}

/// Gates the [Video] subtree on [MediaKitPlayerEngine.nativeBackendAllowed].
///
/// While the gate is closed the stage is a bare placeholder — mpv must not be
/// allocated until the previous engine's WebView has detached. The swap arms
/// the gate with `prepareNativeBackend()` *after* that detach; this state
/// listens to [MediaKitPlayerEngine.nativeBackendAllowedListenable] so an
/// already-mounted placeholder rebuilds and mounts [Video] immediately — the
/// signal that used to ride a second hand-bumped `playerEngineRevProvider`
/// bump (issue #751: the rev is now the identity module's change signal, and
/// stage inputs notify through the engine that owns them). If the flip lands
/// before the first build, [build] simply reads `true` and mounts directly.
class _MediaKitStageGateState extends State<MediaKitVideoStage> {
  late Object _stageToken;

  @override
  void initState() {
    super.initState();
    _stageToken = widget.engine.stageAttachHandle.registerMountedStage();
    widget.engine.stageAttachHandle.nativeBackendAllowedListenable.addListener(
      _rebuild,
    );
  }

  @override
  void didUpdateWidget(covariant MediaKitVideoStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.engine, widget.engine)) return;
    oldWidget.engine.stageAttachHandle.nativeBackendAllowedListenable
        .removeListener(_rebuild);
    oldWidget.engine.stageAttachHandle.unregisterMountedStage(_stageToken);
    _stageToken = widget.engine.stageAttachHandle.registerMountedStage();
    widget.engine.stageAttachHandle.nativeBackendAllowedListenable.addListener(
      _rebuild,
    );
  }

  @override
  void dispose() {
    widget.engine.stageAttachHandle.nativeBackendAllowedListenable
        .removeListener(_rebuild);
    widget.engine.stageAttachHandle.unregisterMountedStage(_stageToken);
    super.dispose();
  }

  void _rebuild() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final engine = widget.engine;
    if (widget.maxWidth <= 0 || widget.maxHeight <= 0) {
      return const SizedBox.shrink();
    }
    if (!engine.stageAttachHandle.nativeBackendAllowed) {
      return const ColoredBox(color: Colors.black);
    }

    return ColoredBox(
      color: Colors.black,
      child: _MediaKitVideoStage(
        controller: engine.videoController,
        onAttached: engine.stageAttachHandle.markControllerAttached,
        maxWidth: widget.maxWidth,
        maxHeight: widget.maxHeight,
      ),
    );
  }
}

/// Mounts media_kit [Video] and relayouts it once the native texture exists.
///
/// A kick on the first Flutter frame is too early — [Texture] is still a
/// 1×1 placeholder, so the layout is a no-op. Dragging the transcript splitter
/// works because it changes the viewport *after* frames are flowing. Listen
/// for texture id/rect (and first-frame) and then pulse [Video] width/height.
class _MediaKitVideoStage extends StatefulWidget {
  const _MediaKitVideoStage({
    required this.controller,
    required this.onAttached,
    required this.maxWidth,
    required this.maxHeight,
  });

  final VideoController controller;
  final VoidCallback onAttached;
  final double maxWidth;
  final double maxHeight;

  @override
  State<_MediaKitVideoStage> createState() => _MediaKitVideoStageState();
}

class _MediaKitVideoStageState extends State<_MediaKitVideoStage> {
  var _nudge = false;
  var _kicked = false;
  int? _videoWidth;
  int? _videoHeight;
  StreamSubscription<int?>? _widthSub;
  StreamSubscription<int?>? _heightSub;

  bool get _hasVideoDimensions =>
      (_videoWidth ?? 0) > 0 && (_videoHeight ?? 0) > 0;

  @override
  void initState() {
    super.initState();
    _attachController(widget.controller);
    widget.onAttached();
    _onTexture();
    unawaited(_kickAfterFirstFrame());
  }

  @override
  void didUpdateWidget(covariant _MediaKitVideoStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      _detachController(oldWidget.controller);
      _attachController(widget.controller);
      widget.onAttached();
      _kicked = false;
      _onTexture();
      unawaited(_kickAfterFirstFrame());
    }
    final dw = (oldWidget.maxWidth - widget.maxWidth).abs();
    final dh = (oldWidget.maxHeight - widget.maxHeight).abs();
    if (dw > kVideoTextureKickMinViewportDelta ||
        dh > kVideoTextureKickMinViewportDelta) {
      _kicked = false;
      _onTexture();
    }
  }

  @override
  void dispose() {
    _detachController(widget.controller);
    super.dispose();
  }

  void _attachController(VideoController controller) {
    controller.id.addListener(_onTexture);
    controller.rect.addListener(_onTexture);
    _videoWidth = controller.player.state.width;
    _videoHeight = controller.player.state.height;
    _widthSub = controller.player.stream.width.listen((value) {
      _videoWidth = value;
      _onDimensionsChanged();
    });
    _heightSub = controller.player.stream.height.listen((value) {
      _videoHeight = value;
      _onDimensionsChanged();
    });
  }

  void _detachController(VideoController controller) {
    controller.id.removeListener(_onTexture);
    controller.rect.removeListener(_onTexture);
    unawaited(_widthSub?.cancel());
    unawaited(_heightSub?.cancel());
    _widthSub = null;
    _heightSub = null;
  }

  void _onDimensionsChanged() {
    if (!mounted) return;
    if (!_hasVideoDimensions) {
      _kicked = false;
      return;
    }
    _onTexture();
  }

  Future<void> _kickAfterFirstFrame() async {
    try {
      await widget.controller.waitUntilFirstFrameRendered;
    } on Object {
      return;
    }
    if (!mounted || !_hasVideoDimensions) return;
    _onTexture();
  }

  void _onTexture() {
    if (!_hasVideoDimensions) return;
    final id = widget.controller.id.value;
    final rect = widget.controller.rect.value;
    if (id == null || rect == null || rect.width <= 1 || rect.height <= 1) {
      return;
    }
    _scheduleKick();
  }

  void _scheduleKick() {
    if (_kicked) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _kick());
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _kick() {
    if (!mounted || _kicked || !_hasVideoDimensions) return;
    _kicked = true;
    setState(() => _nudge = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _nudge = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final inset = _nudge ? kVideoTextureKickInset : 0.0;
    final w = widget.maxWidth > inset
        ? widget.maxWidth - inset
        : widget.maxWidth;
    final h = widget.maxHeight > inset
        ? widget.maxHeight - inset
        : widget.maxHeight;
    return ExcludeSemantics(
      child: Video(
        controller: widget.controller,
        controls: null,
        width: w,
        height: h,
        fit: BoxFit.contain,
        fill: Colors.black,
        subtitleViewConfiguration: const SubtitleViewConfiguration(
          visible: false,
        ),
      ),
    );
  }
}
