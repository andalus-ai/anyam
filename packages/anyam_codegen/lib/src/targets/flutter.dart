import '../target.dart';

const flutterTarget = Target({
  'move': "if (!await controller.beforeStep('{{blockId}}')) return;\nruntime.visit('{{blockId}}');\nruntime.turtle.move({{n}});",
  'turn': "if (!await controller.beforeStep('{{blockId}}')) return;\nruntime.visit('{{blockId}}');\nruntime.turtle.turn({{n}});",
  'set': "if (!await controller.beforeStep('{{blockId}}')) return;\nruntime.visit('{{blockId}}');\nv_{{name}} = {{n}};\nruntime.recordVariable('{{blockId}}', '{{name}}', v_{{name}}, controller.steps);",
  'add': "if (!await controller.beforeStep('{{blockId}}')) return;\nruntime.visit('{{blockId}}');\nv_{{name}} += {{n}};\nruntime.recordVariable('{{blockId}}', '{{name}}', v_{{name}}, controller.steps);",
  'repeat': "for (var i{{d}} = 0, total{{d}} = ({{n}}).toInt(); i{{d}} < total{{d}}; i{{d}}++) {\nif (!await controller.beforeStep('{{blockId}}')) return;\nruntime.visit('{{blockId}}');\nruntime.recordLoop('{{blockId}}', i{{d}} + 1, total{{d}}, controller.steps);\n{{body}}\n}",
  'if': "if (!await controller.beforeStep('{{blockId}}')) return;\nruntime.visit('{{blockId}}');\nif (runtime.recordDecision('{{blockId}}', '{{c}}', ({{c}}), controller.steps)) {\n{{body}}\n}",
  'else': 'else {\n{{body}}\n}',
  'visit': "if (!await controller.beforeStep('{{blockId}}')) return;\nruntime.visit('{{blockId}}');",
  'decl': "  num v_{{name}} = 0;\nruntime.variables['{{name}}'] = v_{{name}};",
  'program': r'''
import 'dart:async';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

void main() => runApp(const AnyamProgram());

class AnyamProgram extends StatefulWidget {
  const AnyamProgram({super.key});
  @override
  State<AnyamProgram> createState() => _AnyamProgramState();
}

class _AnyamProgramState extends State<AnyamProgram> {
  final runtime = AnyamRuntime();
  final controller = AnyamExecutionController();

  @override
  void initState() {
    super.initState();
    controller.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _run({bool singleStep = false}) =>
      controller.start(() => _execute(runtime, controller), singleStep: singleStep);

  @override
  void dispose() {
    controller.removeListener(_refresh);
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(home: Scaffold(
      appBar: AppBar(title: const Text('Anyam Program')),
      body: Column(children: [
        Wrap(spacing: 8, children: [
          FilledButton(onPressed: controller.isActive ? null : () => _run(), child: const Text('Run')),
          FilledButton.tonal(onPressed: controller.isPaused ? controller.resume : null, child: const Text('Resume')),
          OutlinedButton(onPressed: controller.isRunning ? controller.pause : null, child: const Text('Pause')),
          OutlinedButton(
            onPressed: controller.isPaused ? controller.step :
              controller.isActive ? null : () => _run(singleStep: true),
            child: const Text('Step'),
          ),
          TextButton(onPressed: () {
            controller.reset();
            runtime.reset();
            setState(() {});
          }, child: const Text('Reset')),
        ]),
        Text('Status: ' + controller.status.name + ' • Steps: ' + controller.steps.toString()),
        if (runtime.variables.isNotEmpty)
          Card(child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Variables', style: TextStyle(fontWeight: FontWeight.bold)),
              Wrap(spacing: 12, children: runtime.variables.entries.map((entry) =>
                Text(entry.key + ' = ' + entry.value.toString()),
              ).toList()),
              for (final event in runtime.variableEvents.reversed.take(5))
                Text('#' + event.step.toString() + ' ' + event.blockId + ': ' +
                  event.name + ' = ' + event.value.toString()),
            ]),
          )),
        if (runtime.decisionEvents.isNotEmpty)
          Card(child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Conditions', style: TextStyle(fontWeight: FontWeight.bold)),
              for (final event in runtime.decisionEvents.reversed.take(5))
                Text('#' + event.step.toString() + ' ' + event.blockId + ': ' +
                  event.expression + ' → ' + (event.result ? 'true' : 'false')),
            ]),
          )),
        if (runtime.loopEvents.isNotEmpty)
          Card(child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Loops', style: TextStyle(fontWeight: FontWeight.bold)),
              for (final event in runtime.loopEvents.reversed.take(5))
                Text('#' + event.step.toString() + ' ' + event.blockId +
                  ': iteration ' + event.iteration.toString() + '/' + event.total.toString()),
            ]),
          )),
        if (controller.diagnostic != null)
          ListTile(
            leading: const Icon(Icons.error_outline, color: Colors.red),
            title: Text(controller.diagnostic!.message),
            subtitle: Text(controller.diagnostic!.code + ' • ' + (controller.diagnostic!.blockId ?? 'unknown block')),
          ),
        Expanded(flex: 3, child: Center(child: CustomPaint(
          painter: runtime.turtle, size: const Size(640, 480),
        ))),
        const Divider(height: 1),
        Expanded(flex: 2, child: ListView.builder(
          itemCount: runtime.events.length,
          itemBuilder: (context, index) {
            final event = runtime.events[index];
            final active = event.blockId == controller.currentBlockId &&
                event.step == controller.steps;
            return ListTile(
              dense: true, selected: active,
              leading: Text('#' + event.step.toString()),
              title: Text(event.blockId),
              subtitle: const Text('Executed source block'),
            );
          },
        )),
      ]),
    ));
  }
}

Future<void> _execute(
  AnyamRuntime runtime,
  AnyamExecutionController controller,
) async {
{{decls}}
{{body}}
}

enum AnyamExecutionStatus { idle, running, paused, completed, stopped, failed }

class AnyamRuntimeDiagnostic {
  const AnyamRuntimeDiagnostic({
    required this.code,
    required this.message,
    required this.blockId,
    required this.step,
  });
  final String code;
  final String message;
  final String? blockId;
  final int step;
}

class AnyamExecutionController extends ChangeNotifier {
  AnyamExecutionStatus status = AnyamExecutionStatus.idle;
  Completer<void>? _gate;
  bool _stopRequested = false;
  bool _pauseAfterStep = false;
  int steps = 0;
  String? currentBlockId;
  AnyamRuntimeDiagnostic? diagnostic;
  static const int maxSteps = 5000;

  bool get isActive => status == AnyamExecutionStatus.running || status == AnyamExecutionStatus.paused;
  bool get isRunning => status == AnyamExecutionStatus.running;
  bool get isPaused => status == AnyamExecutionStatus.paused;

  Future<void> start(Future<void> Function() execute, {bool singleStep = false}) async {
    if (isActive) return;
    _stopRequested = false;
    steps = 0;
    currentBlockId = null;
    diagnostic = null;
    status = AnyamExecutionStatus.running;
    _pauseAfterStep = singleStep;
    notifyListeners();
    try {
      await execute();
      if (!_stopRequested && status != AnyamExecutionStatus.failed) {
        status = AnyamExecutionStatus.completed;
      }
    } catch (error) {
      diagnostic = AnyamRuntimeDiagnostic(
        code: 'runtime_error',
        message: 'Execution failed: ' + error.toString(),
        blockId: currentBlockId,
        step: steps,
      );
      status = AnyamExecutionStatus.failed;
    } finally {
      _gate = null;
      if (_stopRequested) status = AnyamExecutionStatus.stopped;
      notifyListeners();
    }
  }

  Future<bool> beforeStep(String blockId) async {
    if (_stopRequested || status == AnyamExecutionStatus.failed) return false;
    if (status == AnyamExecutionStatus.paused) await _gate?.future;
    if (_stopRequested) return false;
    if (steps >= maxSteps) {
      diagnostic = AnyamRuntimeDiagnostic(
        code: 'step_limit_exceeded',
        message: 'Execution stopped after ' + maxSteps.toString() + ' steps to prevent an infinite loop.',
        blockId: blockId,
        step: steps,
      );
      status = AnyamExecutionStatus.failed;
      notifyListeners();
      return false;
    }
    steps++;
    currentBlockId = blockId;
    if (_pauseAfterStep) {
      _pauseAfterStep = false;
      status = AnyamExecutionStatus.paused;
      _gate = Completer<void>();
    }
    notifyListeners();
    await Future<void>.delayed(Duration.zero);
    return true;
  }

  void pause() {
    if (!isRunning) return;
    status = AnyamExecutionStatus.paused;
    _gate = Completer<void>();
    notifyListeners();
  }

  void resume() {
    if (!isPaused) return;
    status = AnyamExecutionStatus.running;
    final gate = _gate;
    _gate = null;
    if (gate != null && !gate.isCompleted) gate.complete();
    notifyListeners();
  }

  void step() {
    if (!isPaused) return;
    _pauseAfterStep = true;
    resume();
  }

  void reset() {
    _stopRequested = true;
    final gate = _gate;
    _gate = null;
    if (gate != null && !gate.isCompleted) gate.complete();
    status = AnyamExecutionStatus.stopped;
    steps = 0;
    currentBlockId = null;
    diagnostic = null;
    notifyListeners();
  }
}

class AnyamTraceEvent {
  const AnyamTraceEvent({required this.step, required this.blockId});
  final int step;
  final String blockId;
}

class AnyamVariableEvent {
  const AnyamVariableEvent({
    required this.step,
    required this.blockId,
    required this.name,
    required this.value,
  });
  final int step;
  final String blockId;
  final String name;
  final num value;
}

class AnyamDecisionEvent {
  const AnyamDecisionEvent({required this.step, required this.blockId, required this.expression, required this.result});
  final int step;
  final String blockId;
  final String expression;
  final bool result;
}

class AnyamLoopEvent {
  const AnyamLoopEvent({required this.step, required this.blockId, required this.iteration, required this.total});
  final int step;
  final String blockId;
  final int iteration;
  final int total;
}

class AnyamRuntime {
  final List<AnyamTraceEvent> events = [];
  final Map<String, num> variables = {};
  final List<AnyamVariableEvent> variableEvents = [];
  final List<AnyamDecisionEvent> decisionEvents = [];
  final List<AnyamLoopEvent> loopEvents = [];
  final AnyamTurtle turtle = AnyamTurtle();
  void visit(String blockId) {
    events.add(AnyamTraceEvent(step: events.length + 1, blockId: blockId));
  }
  void recordVariable(String blockId, String name, num value, int step) {
    variables[name] = value;
    variableEvents.add(AnyamVariableEvent(
      step: step, blockId: blockId, name: name, value: value,
    ));
  }
  bool recordDecision(String blockId, String expression, bool result, int step) {
    decisionEvents.add(AnyamDecisionEvent(
      step: step, blockId: blockId, expression: expression, result: result,
    ));
    return result;
  }
  void recordLoop(String blockId, int iteration, int total, int step) {
    loopEvents.add(AnyamLoopEvent(
      step: step, blockId: blockId, iteration: iteration, total: total,
    ));
  }
  void reset() {
    events.clear();
    variables.clear();
    variableEvents.clear();
    decisionEvents.clear();
    loopEvents.clear();
    turtle.reset();
  }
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
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.drawPath(_path, Paint()
      ..color = const Color(0xFF3949AB)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3);
    canvas.restore();
  }
  @override
  bool shouldRepaint(covariant AnyamTurtle oldDelegate) => true;
}
''',
}, '  ', indentBody: false);
