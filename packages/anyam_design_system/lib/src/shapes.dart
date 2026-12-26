import 'package:material_ui/material_ui.dart';
import 'tokens.dart';
import 'block_layout.dart';

enum BlockShapeKind { statement, statementContainer, reporter, boolean }

typedef BlockShapeBuilder = Path Function(Size size);

class BlockShape {
  const BlockShape({
    required this.id,
    required this.kind,
    required this.buildPath,
  });

  final String id;
  final BlockShapeKind kind;
  final BlockShapeBuilder buildPath;
}

class ShapeRegistry {
  ShapeRegistry([Iterable<BlockShape> initial = const []]) {
    for (final shape in initial) {
      register(shape);
    }
  }

  final Map<String, BlockShape> _shapes = {};

  Iterable<BlockShape> get all => _shapes.values;

  void register(BlockShape shape) {
    if (shape.id.trim().isEmpty) {
      throw ArgumentError.value(shape.id, 'shape.id', 'Must not be empty.');
    }
    if (_shapes.containsKey(shape.id)) {
      throw StateError('Duplicate block shape: ${shape.id}');
    }
    _shapes[shape.id] = shape;
  }

  BlockShape operator [](String id) =>
      _shapes[id] ?? (throw StateError('Unknown block shape: $id'));

  bool contains(String id) => _shapes.containsKey(id);
}

Path _reporter(Size size) => Path()
  ..addRRect(RRect.fromRectAndRadius(
    Offset.zero & size,
    Radius.circular(size.height * BlockGeometry.reporterRadiusFactor),
  ));

Path _boolean(Size size) {
  const inset = BlockGeometry.booleanPointInset;
  return Path()
    ..addPolygon([
      Offset(0, size.height / 2),
      const Offset(inset, 0),
      Offset(size.width - inset, 0),
      Offset(size.width, size.height / 2),
      Offset(size.width - inset, size.height),
      Offset(inset, size.height),
    ], true);
}

Path _statement(Size size) => _outline(size, cavity: false);
Path _container(Size size) => _outline(size, cavity: true);

/// Statement outlines reserve connector depth inside [size], so the painter
/// never draws outside its own layout bounds or relies on parent overflow.
Path _outline(Size size, {required bool cavity}) {
  const m = BlockLayoutMetrics.standard;
  final width = size.width;
  final bodyBottom = size.height - BlockGeometry.connectorDepth;
  const connector = BlockGeometry.connectorWidth;
  const depth = BlockGeometry.connectorDepth;
  final cavityBottom = bodyBottom - BlockGeometry.cavityBottomPadding;
  final path = Path()
    ..moveTo(0, 0)
    ..lineTo(connector - 2, 0)
    ..lineTo(connector + 2, depth)
    ..lineTo(connector + 16, depth)
    ..lineTo(connector + 20, 0)
    ..lineTo(m.topNotchStart, 0)
    ..lineTo(m.topNotchOuter, m.notchDepth)
    ..lineTo(m.topNotchInner, m.notchDepth)
    ..lineTo(m.topNotchEnd, 0)
    ..lineTo(width, 0);

  if (cavity) {
    path
      ..lineTo(width, BlockGeometry.cavityHeaderHeight)
      ..lineTo(58, BlockGeometry.cavityHeaderHeight)
      ..lineTo(54, BlockGeometry.cavityHeaderHeight + depth)
      ..lineTo(40, BlockGeometry.cavityHeaderHeight + depth)
      ..lineTo(36, BlockGeometry.cavityHeaderHeight)
      ..lineTo(connector + 2, BlockGeometry.cavityHeaderHeight)
      ..lineTo(connector + 2, cavityBottom)
      ..lineTo(width, cavityBottom);
  }

  return path
    ..lineTo(width, bodyBottom)
    ..lineTo(connector + 20, bodyBottom)
    ..lineTo(connector + 16, size.height)
    ..lineTo(connector + 2, size.height)
    ..lineTo(connector - 2, bodyBottom)
    ..lineTo(0, bodyBottom)
    ..close();
}

      ..lineTo(width, m.headerHeight)
      ..lineTo(m.cavityNotchStart, m.headerHeight)
      ..lineTo(m.cavityNotchOuter, m.headerHeight + m.notchDepth)
      ..lineTo(m.cavityNotchInner, m.headerHeight + m.notchDepth)
      ..lineTo(m.cavityNotchEnd, m.headerHeight)
      ..lineTo(m.cavityContentInset - 2, m.headerHeight)
      ..lineTo(m.cavityContentInset - 2, height - m.cavityBottomSpacing)
      ..lineTo(width, height - m.cavityBottomSpacing);
  }

  return path
    ..lineTo(width, height)
    ..lineTo(m.topNotchEnd, height)
    ..lineTo(m.topNotchInner, height + m.notchDepth)
    ..lineTo(m.topNotchOuter, height + m.notchDepth)
    ..lineTo(m.topNotchStart, height)
    ..lineTo(0, height)
    ..close();
}

Path _hat(Size size) => Path.combine(PathOperation.union, _container(size),
    Path()..addOval(const Rect.fromLTWH(0, -8, 80, 16)));

final shapeRegistry = ShapeRegistry([
  BlockShape(id: 'hat', kind: BlockShapeKind.statementContainer,
      buildPath: _hat),
  BlockShape(id: 'stack', kind: BlockShapeKind.statement,
      buildPath: _statement),
  BlockShape(id: 'cavity', kind: BlockShapeKind.statementContainer,
      buildPath: _container),
  BlockShape(id: 'reporter', kind: BlockShapeKind.reporter,
      buildPath: _reporter),
  BlockShape(id: 'boolean', kind: BlockShapeKind.boolean,
      buildPath: _boolean),
]);

final shapes = <String, Path Function(Size)>{
  for (final shape in shapeRegistry.all) shape.id: shape.buildPath,
};

class BlockPainter extends CustomPainter {
  BlockPainter(this.shape, this.color, this.active, {this.hovered = false});

  final String shape;
  final int color;
  final bool active;
  final bool hovered;

  Path pathFor(Size size) => shapeRegistry[shape].buildPath(size);

  bool containsPoint(Offset position, Size size) => pathFor(size).contains(position);

  @override
  void paint(Canvas canvas, Size size) {
    final path = pathFor(size);
    canvas.drawPath(path, Paint()..color = Color(color));
    if (hovered && !active) {
      canvas.drawPath(
        path,
        Paint()..color = const Color.fromARGB(26, 255, 255, 255),
      );
    }
    if (active) {
      canvas.drawPath(
        path,
        Paint()
          ..color = BlockInteraction.selected
          ..style = PaintingStyle.stroke
          ..strokeWidth = BlockGeometry.selectionStrokeWidth,
      );
    }
  }

  @override
  bool shouldRepaint(BlockPainter old) =>
      old.active != active ||
      old.hovered != hovered ||
      old.shape != shape ||
      old.color != color;
}
