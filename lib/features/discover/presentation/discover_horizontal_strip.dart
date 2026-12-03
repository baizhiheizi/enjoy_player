import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/interaction/horizontal_drag_scroll_behavior.dart';

class DiscoverHorizontalStrip extends StatefulWidget {
  const DiscoverHorizontalStrip({
    super.key,
    required this.height,
    required this.itemCount,
    required this.itemBuilder,
    required this.separatorBuilder,
    this.padding,
  });

  final double height;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final IndexedWidgetBuilder separatorBuilder;
  final EdgeInsetsGeometry? padding;

  @override
  State<DiscoverHorizontalStrip> createState() =>
      _DiscoverHorizontalStripState();
}

class _DiscoverHorizontalStripState extends State<DiscoverHorizontalStrip> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      child: ScrollConfiguration(
        behavior: const HorizontalDragScrollBehavior(),
        child: Scrollbar(
          controller: _controller,
          interactive: true,
          notificationPredicate: (notification) =>
              notification.metrics.axis == Axis.horizontal,
          child: ListView.separated(
            controller: _controller,
            scrollDirection: Axis.horizontal,
            primary: false,
            padding: widget.padding,
            itemCount: widget.itemCount,
            itemBuilder: widget.itemBuilder,
            separatorBuilder: widget.separatorBuilder,
          ),
        ),
      ),
    );
  }
}
