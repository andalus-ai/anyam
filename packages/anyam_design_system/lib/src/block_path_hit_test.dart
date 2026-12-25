import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'shapes.dart';

/// Restricts descendant pointer hit testing to a registered block outline.
///
/// Painting and layout remain owned by [child]; this widget only changes
/// which points inside the child's bounds can receive pointer events.
class BlockPathHitTest extends SingleChildRenderObjectWidget {
  const BlockPathHitTest({
    super.key,
    required this.shape,
    required super.child,
  });

  final String shape;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderBlockPathHitTest(shape);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderBlockPathHitTest renderObject,
  ) {
    renderObject.shape = shape;
  }
}

class _RenderBlockPathHitTest extends RenderProxyBox {
  _RenderBlockPathHitTest(this._shape);

  String _shape;

  set shape(String value) {
    if (_shape == value) return;
    _shape = value;
    markNeedsSemanticsUpdate();
  }

  @override
  bool hitTest(
    BoxHitTestResult result, {
    required Offset position,
  }) {
    if (!shapeRegistry[_shape].buildPath(size).contains(position)) {
      return false;
    }
    return super.hitTest(result, position: position);
  }
}
