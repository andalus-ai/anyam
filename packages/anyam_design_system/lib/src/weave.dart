import 'package:material_ui/material_ui.dart';

/// Woven backdrop for the workspace ("anyam" means to weave).
class Weave extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..color = const Color(0x141F2A44);
    for (var x = 0.0; x < s.width; x += 24) {
      for (var y = 0.0; y < s.height; y += 24) {
        final across = ((x + y) / 24).round().isEven;
        c.drawRect(
            Rect.fromLTWH(x, y, across ? 20 : 6, across ? 6 : 20), p);
      }
    }
  }

  @override
  bool shouldRepaint(Weave old) => false;
}

