import 'package:material_ui/material_ui.dart';

/// Shape registry: appearance only. Register a path to add a shape.
final shapes = <String, Path Function(Size)>{
  'reporter': (s) => Path()
    ..addRRect(RRect.fromRectAndRadius(
        Offset.zero & s, Radius.circular(s.height / 2))),
  'boolean': (s) => Path()
    ..addPolygon([
      Offset(0, s.height / 2),
      const Offset(12, 0),
      Offset(s.width - 12, 0),
      Offset(s.width, s.height / 2),
      Offset(s.width - 12, s.height),
      Offset(12, s.height),
    ], true),
  'stack': (s) => _outline(s, false),
  'cavity': (s) => _outline(s, true),
};

Path _outline(Size s, bool cavity) {
  final w = s.width, h = s.height;
  final p = Path()
    ..addPolygon(const [Offset(0, 0), Offset(16, 0), Offset(20, 5),
      Offset(34, 5), Offset(38, 0)], false)
    ..lineTo(w, 0);
  if (cavity) {
    p
      ..lineTo(w, 48)
      ..lineTo(58, 48)
      ..lineTo(54, 53)
      ..lineTo(40, 53)
      ..lineTo(36, 48)
      ..lineTo(20, 48)
      ..lineTo(20, h - 16)
      ..lineTo(w, h - 16);
  }
  return p
    ..lineTo(w, h)
    ..lineTo(38, h)
    ..lineTo(34, h + 5)
    ..lineTo(20, h + 5)
    ..lineTo(16, h)
    ..lineTo(0, h)
    ..close();
}

class BlockPainter extends CustomPainter {
  BlockPainter(this.shape, this.color, this.active);
  final String shape;
  final int color;
  final bool active;
  @override
  void paint(Canvas canvas, Size size) {
    final path = shapes[shape]!(size);
    canvas.drawPath(path, Paint()..color = Color(color));
    if (active) {
      canvas.drawPath(
          path,
          Paint()
            ..color = const Color(0xFFFFC53D)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4);
    }
  }

  @override
  bool shouldRepaint(BlockPainter old) =>
      old.active != active || old.shape != shape || old.color != color;
}

