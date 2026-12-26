import '../target.dart';

const flutterTarget = Target({
  'move': "runtime.visit('{{blockId}}');\nruntime.turtle.move({{n}});",
  'turn': "runtime.visit('{{blockId}}');\nruntime.turtle.turn({{n}});",
  'set': "runtime.visit('{{blockId}}');\nv_{{name}} = {{n}};",
  'add': "runtime.visit('{{blockId}}');\nv_{{name}} += {{n}};",
  'repeat': "for (var i{{d}} = 0; i{{d}} < ({{n}}).toInt(); i{{d}}++) {\nruntime.visit('{{blockId}}');\n{{body}}\n}",
  'if': "runtime.visit('{{blockId}}');\nif ({{c}}) {\n{{body}}\n}",
  'else': 'else {\n{{body}}\n}',
  'visit': "runtime.visit('{{blockId}}');",
  'decl': '    num v_{{name}} = 0;',
  'program': r'''import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
void main() => runApp(const AnyamProgram());
class AnyamProgram extends StatelessWidget {
  const AnyamProgram({super.key});
  @override
  Widget build(BuildContext context) {
    final runtime = AnyamRuntime();
{{decls}}
{{body}}
    return MaterialApp(home: Scaffold(
      appBar: AppBar(title: const Text('Anyam Program')),
      body: Column(children: [
        Expanded(child: Center(child: CustomPaint(painter: runtime.turtle, size: const Size(640, 480)))),
        Expanded(child: ListView.builder(itemCount: runtime.events.length, itemBuilder: (context, index) {
          final event = runtime.events[index];
          return ListTile(title: Text(event.blockId), leading: Text('#' + event.step.toString()));
        })),
      ])),
    );
  }
}
class AnyamTraceEvent {
  const AnyamTraceEvent({required this.step, required this.blockId});
  final int step;
  final String blockId;
}
class AnyamRuntime {
  AnyamRuntime({this.onTrace});
  final void Function(AnyamTraceEvent event)? onTrace;
  final List<AnyamTraceEvent> events = [];
  final AnyamTurtle turtle = AnyamTurtle();
  void visit(String blockId) {
    final event = AnyamTraceEvent(step: events.length + 1, blockId: blockId);
    events.add(event);
    onTrace?.call(event);
  }
  void reset() { events.clear(); turtle.reset(); }
}
class AnyamTurtle extends CustomPainter {
  final Path _path = Path();
  double _x = 0, _y = 0, _heading = 0;
  AnyamTurtle() { _path.moveTo(0, 0); }
  void move(num distance) {
    final radians = _heading * math.pi / 180;
    _x += math.cos(radians) * distance;
    _y += math.sin(radians) * distance;
    _path.lineTo(_x, _y);
  }
  void turn(num degrees) { _heading += degrees; }
  void reset() { _path.reset(); _x = 0; _y = 0; _heading = 0; _path.moveTo(0, 0); }
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save(); canvas.translate(size.width / 2, size.height / 2);
    canvas.drawPath(_path, Paint()..color = const Color(0xFF3949AB)..style = PaintingStyle.stroke..strokeWidth = 3);
    canvas.restore();
  }
  @override
  bool shouldRepaint(covariant AnyamTurtle oldDelegate) => true;
}
''',
}, '    ', indentBody: true);
