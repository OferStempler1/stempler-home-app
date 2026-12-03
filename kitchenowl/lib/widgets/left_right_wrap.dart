import 'package:flutter/widgets.dart';
import 'package:flutter/rendering.dart';
import 'dart:math' as math;

/// [left] goes at the start and [right] at the end of the line, so they swap
/// sides in right-to-left text; [right] wraps below when both don't fit.
class LeftRightWrap extends MultiChildRenderObjectWidget {
  final double crossAxisSpacing;

  LeftRightWrap({
    super.key,
    required Widget left,
    required Widget right,
    this.crossAxisSpacing = 0,
  }) : super(children: [left, right]);

  @override
  RenderLeftRightWrap createRenderObject(BuildContext context) =>
      RenderLeftRightWrap(
        crossAxisSpacing: crossAxisSpacing,
        textDirection: Directionality.of(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderLeftRightWrap renderObject,
  ) =>
      renderObject.textDirection = Directionality.of(context);
}

class LeftRightWrapParentData extends ContainerBoxParentData<RenderBox> {}

class RenderLeftRightWrap extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, LeftRightWrapParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, LeftRightWrapParentData> {
  final double crossAxisSpacing;
  TextDirection _textDirection;
  RenderLeftRightWrap({
    List<RenderBox>? children,
    required this.crossAxisSpacing,
    required TextDirection textDirection,
  }) : _textDirection = textDirection {
    addAll(children);
  }

  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! LeftRightWrapParentData) {
      child.parentData = LeftRightWrapParentData();
    }
  }

  @override
  void performLayout() {
    final BoxConstraints childConstraints = constraints.loosen();

    final RenderBox? leftChild = firstChild;
    final RenderBox? rightChild = lastChild;

    if (leftChild == null || rightChild == null) {
      size = constraints.smallest;

      return;
    }

    leftChild.layout(childConstraints, parentUsesSize: true);
    rightChild.layout(childConstraints, parentUsesSize: true);

    final LeftRightWrapParentData leftParentData =
        leftChild.parentData! as LeftRightWrapParentData;
    final LeftRightWrapParentData rightParentData =
        rightChild.parentData! as LeftRightWrapParentData;

    final bool wrapped =
        leftChild.size.width + rightChild.size.width > constraints.maxWidth;

    final rtl = _textDirection == TextDirection.rtl;
    leftParentData.offset = Offset(
      rtl ? constraints.maxWidth - leftChild.size.width : 0,
      wrapped
          ? 0
          : math.max((rightChild.size.height - leftChild.size.height) / 2, 0),
    );
    rightParentData.offset = Offset(
      rtl ? 0 : constraints.maxWidth - rightChild.size.width,
      wrapped
          ? leftChild.size.height + crossAxisSpacing
          : math.max((leftChild.size.height - rightChild.size.height) / 2, 0),
    );

    size = Size(
      constraints.maxWidth,
      wrapped
          ? leftChild.size.height + rightChild.size.height + crossAxisSpacing
          : math.max(leftChild.size.height, rightChild.size.height),
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    return defaultHitTestChildren(result, position: position);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    defaultPaint(context, offset);
  }
}
