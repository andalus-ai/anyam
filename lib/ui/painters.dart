import 'package:flutter/material.dart';
import '../state/workspace.dart';

const ink = Color(0xFF1F2A44);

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

class Stage extends CustomPainter {
  Stage(this.ws);
  final Workspace ws;
  @override
  void paint(Canvas c, Size s) {
    c.clipRect(Offset.zero & s);
    c.translate(s.width / 2, s.height / 2);
    final p = Paint()
      ..color = ink
      ..strokeWidth = 3;
    for (final (a, b) in ws.lines) {
      c.drawLine(a, b, p);
    }
    c.drawCircle(ws.pos, 6, Paint()..color = const Color(0xFF9C3D54));
  }

  @override
  bool shouldRepaint(Stage old) => true;
}

