import 'package:material_ui/material_ui.dart';
import 'block_layout.dart';

/// The visual family of a block silhouette. This is presentation metadata;
/// it does not determine compiler behavior or connector compatibility.
enum BlockShapeKind { statement, statementContainer, reporter, boolean }

typedef BlockShapeBuilder = Path Function(Size size);

/// Immutable description of one registered block silhouette.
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

/// Registry for presentation-only block geometry.
///
/// Shape IDs are stable and intentionally match the SVG files under
/// assets/blocks/shapes. Register extension shapes here at app composition
/// time; the core language does not depend on this registry.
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
    Radius.circular(size.height / 2),
  ));

Path _boolean(Size size) => Path()
  ..addPolygon([
    Offset(0, size.height / 2),
    const Offset(12, 0),
    Offset(size.width - 12, 0),
    Offset(size.width, size.height / 2),
    Offset(size.width - 12, size.height),
    Offset(12, size.height),
  ], true);

Path _statement(Size size) => _outline(size, cavity: false);
Path _container(Size size) => _outline(size, cavity: true);

Path _outline(Size size, {required bool cavity}) {
  const m = BlockLayoutMetrics.standard;
  final width = size.width;
  final height = size.height;
  final path = Path()
    ..moveTo(0, 0)
    ..lineTo(m.topNotchStart, 0)
    ..lineTo(m.topNotchOuter, m.notchDepth)
    ..lineTo(m.topNotchInner, m.notchDepth)
    ..lineTo(m.topNotchEnd, 0)
    ..lineTo(width, 0);

  if (cavity) {
    path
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

/// Default shape definitions shared by the built-in blocks.
final shapeRegistry = ShapeRegistry([
  BlockShape(id: 'stack', kind: BlockShapeKind.statement,
      buildPath: _statement),
  BlockShape(id: 'cavity', kind: BlockShapeKind.statementContainer,
      buildPath: _container),
  BlockShape(id: 'reporter', kind: BlockShapeKind.reporter,
      buildPath: _reporter),
  BlockShape(id: 'boolean', kind: BlockShapeKind.boolean,
      buildPath: _boolean),
]);

/// Backwards-compatible path map for existing editor integrations.
final shapes = <String, Path Function(Size)>{
  for (final shape in shapeRegistry.all) shape.id: shape.buildPath,
};

class BlockPainter extends CustomPainter {
  BlockPainter(this.shape, this.color, this.active);
  final String shape;
  final int color;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final path = shapeRegistry[shape].buildPath(size);
    canvas.drawPath(path, Paint()..color = Color(color));
    if (active) {
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFFFFC53D)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4,
      );
    }
  }

  @override
  bool shouldRepaint(BlockPainter old) =>
      old.active != active || old.shape != shape || old.color != color;
}
