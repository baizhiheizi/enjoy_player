part of 'transcript_word_ipa_render.dart';

class _AlignedWordParentData extends ContainerBoxParentData<RenderBox> {}

class SelectableAlignedWords extends MultiChildRenderObjectWidget {
  const SelectableAlignedWords({
    required this.config,
    required super.children,
    super.key,
  });

  final AlignedWordsLayoutConfig config;

  @override
  RenderSelectableAlignedWords createRenderObject(BuildContext context) =>
      RenderSelectableAlignedWords(config: config);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderSelectableAlignedWords renderObject,
  ) => renderObject.update(config);
}

class RenderSelectableAlignedWords extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _AlignedWordParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _AlignedWordParentData>,
        _AlignedWordsLayoutMixin {
  RenderSelectableAlignedWords({required AlignedWordsLayoutConfig config}) {
    _config = config;
    _syncTapRecognizer();
    _rebuildIpaPainters();
  }

  void update(AlignedWordsLayoutConfig config) => _applyConfig(config);

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _AlignedWordParentData) {
      child.parentData = _AlignedWordParentData();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _attachActiveListenable();
  }

  @override
  void detach() {
    _detachActiveListenable();
    super.detach();
  }

  @override
  void dispose() {
    _disposeMixin();
    super.dispose();
  }

  @override
  void performLayout() {
    final slots = <_SlotLayout>[];
    final childConstraints = BoxConstraints(maxWidth: constraints.maxWidth);
    var child = firstChild;
    var i = 0;
    while (child != null && i < _ipaPainters.length) {
      child.layout(childConstraints, parentUsesSize: true);
      slots.add(_slotFor(i, child.size));
      child = childAfter(child);
      i++;
    }
    _slots = slots;
    size = constraints.constrain(_arrangeSlots(slots, constraints.maxWidth));
    child = firstChild;
    i = 0;
    while (child != null && i < slots.length) {
      (child.parentData! as _AlignedWordParentData).offset =
          slots[i].wordOffset;
      child = childAfter(child);
      i++;
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) {
    defaultPaint(context, offset);
    _paintIpaAndUnderline(context.canvas, offset);
  }
}
