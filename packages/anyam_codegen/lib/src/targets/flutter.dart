import '../target.dart';

/// Emits a runnable Flutter Material UI application that draws the turtle path.
const flutterTarget = Target({
  'move': 'turtle.move({{n}});',
  'turn': 'turtle.turn({{n}});',
  'set': 'v_{{name}} = {{n}};',
  'add': 'v_{{name}} += {{n}};',
  'repeat':
      'for (var i{{d}} = 0; i{{d}} < ({{n}}).toInt(); i{{d}}++) {\n{{body}}\n}',
  'if': 'if ({{c}}) {\n{{body}}\n}',
  'else': 'else {\n{{body}}\n}',
  'decl': '    num v_{{name}} = 0;',
  'program': r'''
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const AnyamProgram());
}

class AnyamProgram extends StatelessWidget {
  const AnyamProgram({super.key});

  @override
  Widget build(BuildContext context) {
    final turtle = _AnyamTurtle();
{{decls}}
{{body}}
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('Anyam Program')),
        body: Center(
          child: CustomPaint(
            painter: turtle,
            size: const Size(640, 480),
          ),
        ),
      ),
    );
  }
}

class _AnyamTurtle extends CustomPainter {
  final Path _path = Path();
  double _x = 0;
  double _y = 0;
  double _heading = 0;

  _AnyamTurtle() {
    _path.moveTo(0, 0);
  }

  void move(num distance) {
    final radians = _heading * math.pi / 180;
    _x += math.cos(radians) * distance;
    _y += math.sin(radians) * distance;
    _path.lineTo(_x, _y);
  }

  void turn(num degrees) {
    _heading += degrees;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.drawPath(
      _path,
      Paint()
        ..color = const Color(0xFF3949AB)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _AnyamTurtle oldDelegate) => true;
}
''',
}, '    ', indentBody: true);
