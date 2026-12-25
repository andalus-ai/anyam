import 'package:material_ui/material_ui.dart';
import 'package:anyam_design_system/anyam_design_system.dart';
import 'package:anyam_editor/anyam_editor.dart';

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

