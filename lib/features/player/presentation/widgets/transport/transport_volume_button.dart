/// Volume icon + vertical slider overlay for the transport bar.
///
/// The overlay child is always wrapped in a [Stack]: the theatre lays a
/// non-positioned overlay child out with tight constraints (Flutter 3.44
/// `StackFit.expand` semantics), which would stretch the follower's
/// [SizedBox] popup to the whole window. The [Stack] opts out, so the popup
/// takes its intrinsic size on the hover path as well as the pinned one, and
/// stays transparent to pointer events outside the popup unless it is pinned.
library;

import 'dart:async';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_chrome_icon.dart';
import 'package:enjoy_player/features/player/application/player_preferences_provider.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class TransportVolumeButton extends ConsumerStatefulWidget {
  const TransportVolumeButton({super.key});

  @override
  ConsumerState<TransportVolumeButton> createState() =>
      _TransportVolumeButtonState();
}

class _TransportVolumeButtonState extends ConsumerState<TransportVolumeButton> {
  static const double _popupW = 44;
  static const double _popupH = 152;

  final OverlayPortalController _portal = OverlayPortalController();
  final LayerLink _link = LayerLink();
  Timer? _hideTimer;
  bool _hovering = false;
  bool _pinned = false;

  void _cancelHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = null;
  }

  void _syncPopup() {
    final visible = _hovering || _pinned;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (visible) {
        if (!_portal.isShowing) _portal.show();
      } else if (_portal.isShowing) {
        _portal.hide();
      }
    });
  }

  void _onPointerInside(bool inside) {
    _hovering = inside;
    if (inside) {
      _cancelHideTimer();
      _syncPopup();
    } else if (!_pinned) {
      _cancelHideTimer();
      _hideTimer = Timer(const Duration(milliseconds: 200), () {
        if (!mounted || _hovering || _pinned) return;
        _syncPopup();
      });
    }
  }

  void _togglePopup() {
    _cancelHideTimer();
    setState(() => _pinned = !_pinned);
    _syncPopup();
  }

  void _dismissPinned() {
    if (!_pinned) return;
    setState(() => _pinned = false);
    _syncPopup();
  }

  @override
  void dispose() {
    _cancelHideTimer();
    super.dispose();
  }

  Widget _sliderCard(BuildContext overlayCtx) {
    final t = EnjoyThemeTokens.of(context);
    final instant = MediaQuery.disableAnimationsOf(context);
    final card = DecoratedBox(
      decoration: ShapeDecoration(
        color: t.raised,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(t.radiusMd),
          side: BorderSide(color: t.line),
        ),
        shadows: t.shadowFloat,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: SizedBox(
          width: _popupW,
          height: _popupH,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: RotatedBox(
              quarterTurns: 3,
              child: SliderTheme(
                data: SliderTheme.of(overlayCtx).copyWith(
                  trackHeight: 3,
                  activeTrackColor: t.original,
                  inactiveTrackColor: t.sunk,
                  thumbColor: t.original,
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 6,
                  ),
                  overlayShape: SliderComponentShape.noOverlay,
                ),
                child: Consumer(
                  builder: (_, ref, _) {
                    final vol = ref
                        .watch(
                          playerPreferencesCtrlProvider.select((p) => p.volume),
                        )
                        .clamp(0.0, 1.0);
                    return Slider(
                      value: vol,
                      onChanged: (v) => unawaited(
                        ref
                            .read(playerPreferencesCtrlProvider.notifier)
                            .setVolumeTransient(v),
                      ),
                      onChangeEnd: (v) => unawaited(
                        ref
                            .read(playerPreferencesCtrlProvider.notifier)
                            .setVolume(v),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return MouseRegion(
      onEnter: (_) => _onPointerInside(true),
      onExit: (_) => _onPointerInside(false),
      child: instant
          ? card
          : TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: 1),
              duration: t.motionFast,
              curve: EnjoyThemeTokens.ease,
              builder: (context, value, child) => Opacity(
                opacity: value,
                child: Transform.scale(
                  scale: 0.94 + 0.06 * value,
                  alignment: Alignment.bottomCenter,
                  child: child,
                ),
              ),
              child: card,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final volume = ref.watch(
      playerPreferencesCtrlProvider.select((p) => p.volume),
    );
    final muted = volume <= 0.01;
    final l10n = AppLocalizations.of(context)!;

    return OverlayPortal(
      controller: _portal,
      overlayChildBuilder: (overlayCtx) {
        final popup = CompositedTransformFollower(
          link: _link,
          showWhenUnlinked: false,
          targetAnchor: Alignment.topCenter,
          followerAnchor: Alignment.bottomCenter,
          offset: const Offset(0, -4),
          child: _sliderCard(overlayCtx),
        );
        return Stack(
          children: [
            if (_pinned)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _dismissPinned,
                ),
              ),
            popup,
          ],
        );
      },
      child: CompositedTransformTarget(
        link: _link,
        child: MouseRegion(
          onEnter: (_) => _onPointerInside(true),
          onExit: (_) => _onPointerInside(false),
          child: IconButton(
            tooltip: l10n.volume,
            icon: EnjoyChromeIcon(
              muted ? EnjoyChromeGlyph.volumeOff : EnjoyChromeGlyph.volume,
            ),
            onPressed: _togglePopup,
          ),
        ),
      ),
    );
  }
}
