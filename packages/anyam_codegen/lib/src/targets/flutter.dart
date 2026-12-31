import '../target.dart';

const flutterTarget = Target(
  {
    'move':
        "if (!await controller.beforeStep('{{blockId}}')) return;\nruntime.visit('{{blockId}}');\nruntime.turtle.move({{n}});\nruntime.captureSnapshot('{{blockId}}', controller.steps);",
    'turn':
        "if (!await controller.beforeStep('{{blockId}}')) return;\nruntime.visit('{{blockId}}');\nruntime.turtle.turn({{n}});\nruntime.captureSnapshot('{{blockId}}', controller.steps);",
    'set':
        "if (!await controller.beforeStep('{{blockId}}')) return;\nruntime.visit('{{blockId}}');\nv_{{name}} = {{n}};\nruntime.recordVariable('{{blockId}}', '{{name}}', v_{{name}}, controller.steps);",
    'add':
        "if (!await controller.beforeStep('{{blockId}}')) return;\nruntime.visit('{{blockId}}');\nv_{{name}} += {{n}};\nruntime.recordVariable('{{blockId}}', '{{name}}', v_{{name}}, controller.steps);",
    'repeat':
        "for (var i{{d}} = 0, total{{d}} = ({{n}}).toInt(); i{{d}} < total{{d}}; i{{d}}++) {\nif (!await controller.beforeStep('{{blockId}}')) return;\nruntime.visit('{{blockId}}');\nruntime.recordLoop('{{blockId}}', i{{d}} + 1, total{{d}}, controller.steps);\n{{body}}\n}",
    'if':
        "if (!await controller.beforeStep('{{blockId}}')) return;\nruntime.visit('{{blockId}}');\nif (runtime.recordDecision('{{blockId}}', '{{c}}', ({{c}}), controller.steps)) {\n{{body}}\n}",
    'else': 'else {\n{{body}}\n}',
    'visit':
        "if (!await controller.beforeStep('{{blockId}}')) return;\nruntime.visit('{{blockId}}');",
    'event':
        'Future<void> on_{{name}}() async {\n{{body}}\n}\ncontroller.onClicked = on_{{name}};',
    'decl':
        "  num v_{{name}} = 0;\nruntime.variables['{{name}}'] = v_{{name}};",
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

  Future<void> _run({bool singleStep = false}) {
    controller.onClicked = null;
    return controller.start(() => _execute(runtime, controller), singleStep: singleStep);
  }

  // Taps are ignored while a script runs, and before Run.
  void _clickStage() {
    final handler = controller.onClicked;
    if (handler != null && !controller.isActive) controller.start(handler);
  }

  @override
  void dispose() {
    controller.removeListener(_refresh);
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = runtime.selectedSnapshot;
    final displayVariables = snapshot?.variables ?? runtime.variables;
    // Extension steps save no checkpoint, so the live view counts every event.
    final traceCount = runtime.selectedSnapshotIndex < runtime.snapshots.length - 1
        ? snapshot!.traceEventCount
        : runtime.events.length;
    final variableEvents = runtime.variableEvents.take(snapshot?.variableEventCount ?? runtime.variableEvents.length).toList();
    final decisionEvents = runtime.decisionEvents.take(snapshot?.decisionEventCount ?? runtime.decisionEvents.length).toList();
    final loopEvents = runtime.loopEvents.take(snapshot?.loopEventCount ?? runtime.loopEvents.length).toList();
    final inspectingHistory = snapshot != null && runtime.selectedSnapshotIndex < runtime.snapshots.length - 1;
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
            controller.onClicked = null;
            runtime.reset();
            setState(() {});
          }, child: const Text('Reset')),
        ]),
        Text(inspectingHistory ? 'Inspecting step ' + snapshot!.step.toString() + ' of ' + controller.steps.toString() : 'Status: ' + controller.status.name + ' • Steps: ' + controller.steps.toString()),
        Card(child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(children: [
            const Text('Timeline', style: TextStyle(fontWeight: FontWeight.bold)),
            const Spacer(),
            IconButton(tooltip: 'Previous state', onPressed: controller.isActive || !runtime.canSelectPrevious ? null : () { setState(() => runtime.selectSnapshot(runtime.selectedSnapshotIndex - 1)); }, icon: const Icon(Icons.chevron_left)),
            Text(runtime.snapshots.isEmpty ? '0 / 0' : (runtime.selectedSnapshotIndex + 1).toString() + ' / ' + runtime.snapshots.length.toString()),
            IconButton(tooltip: 'Next state', onPressed: controller.isActive || !runtime.canSelectNext ? null : () { setState(() => runtime.selectSnapshot(runtime.selectedSnapshotIndex + 1)); }, icon: const Icon(Icons.chevron_right)),
            TextButton(onPressed: controller.isActive || !inspectingHistory ? null : () { setState(runtime.showLive); }, child: const Text('Live')),
          ]),
        )),
        if (displayVariables.isNotEmpty)
          Card(child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Variables', style: TextStyle(fontWeight: FontWeight.bold)),
              Wrap(spacing: 12, children: displayVariables.entries.map((entry) =>
                Text(entry.key + ' = ' + entry.value.toString()),
              ).toList()),
              for (final event in variableEvents.reversed.take(5))
                Text('#' + event.step.toString() + ' ' + event.blockId + ': ' +
                  event.name + ' = ' + event.value.toString()),
            ]),
          )),
        if (decisionEvents.isNotEmpty)
          Card(child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Conditions', style: TextStyle(fontWeight: FontWeight.bold)),
              for (final event in decisionEvents.reversed.take(5))
                Text('#' + event.step.toString() + ' ' + event.blockId + ': ' +
                  event.expression + ' → ' + (event.result ? 'true' : 'false')),
            ]),
          )),
        if (loopEvents.isNotEmpty)
          Card(child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Loops', style: TextStyle(fontWeight: FontWeight.bold)),
              for (final event in loopEvents.reversed.take(5))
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
        Expanded(flex: 3, child: Center(child: GestureDetector(
          key: const Key('stage'),
          behavior: HitTestBehavior.opaque,
          onTap: _clickStage,
          child: CustomPaint(painter: runtime.turtle, size: const Size(640, 480)),
        ))),
        const Divider(height: 1),
        Expanded(flex: 2, child: ListView.builder(
          itemCount: traceCount,
          itemBuilder: (context, index) {
            final event = runtime.events[index];
            final activeBlockId = inspectingHistory ? snapshot!.blockId : controller.currentBlockId;
            final activeStep = inspectingHistory ? snapshot!.step : controller.steps;
            final active = event.blockId == activeBlockId && event.step == activeStep;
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
runtime.captureSnapshot('start', controller.steps);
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
  Future<void> Function()? onClicked; // set by a run with a click script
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

class AnyamRuntimeSnapshot {
  const AnyamRuntimeSnapshot({required this.step, required this.blockId, required this.variables, required this.traceEventCount, required this.variableEventCount, required this.decisionEventCount, required this.loopEventCount, required this.turtlePath});
  final int step;
  final String blockId;
  final Map<String, num> variables;
  final int traceEventCount, variableEventCount, decisionEventCount, loopEventCount;
  final Path turtlePath;
}

class AnyamRuntime {
  final List<AnyamTraceEvent> events = [];
  final Map<String, num> variables = {};
  final List<AnyamVariableEvent> variableEvents = [];
  final List<AnyamDecisionEvent> decisionEvents = [];
  final List<AnyamLoopEvent> loopEvents = [];
  final List<AnyamRuntimeSnapshot> snapshots = [];
  int selectedSnapshotIndex = 0;
  final AnyamTurtle turtle = AnyamTurtle();
  bool get canSelectPrevious => snapshots.isNotEmpty && selectedSnapshotIndex > 0;
  bool get canSelectNext => snapshots.isNotEmpty && selectedSnapshotIndex < snapshots.length - 1;
  AnyamRuntimeSnapshot? get selectedSnapshot => snapshots.isEmpty ? null : snapshots[selectedSnapshotIndex];
  void captureSnapshot(String blockId, int step) {
    if (selectedSnapshotIndex < snapshots.length - 1) snapshots.removeRange(selectedSnapshotIndex + 1, snapshots.length);
    snapshots.add(AnyamRuntimeSnapshot(
      step: step, blockId: blockId,
      variables: Map<String, num>.unmodifiable(Map<String, num>.from(variables)),
      traceEventCount: events.length, variableEventCount: variableEvents.length,
      decisionEventCount: decisionEvents.length, loopEventCount: loopEvents.length,
      turtlePath: Path.from(turtle.path),
    ));
    selectedSnapshotIndex = snapshots.length - 1;
    turtle.setPreviewPath(null);
  }
  void selectSnapshot(int index) {
    if (index < 0 || index >= snapshots.length) return;
    selectedSnapshotIndex = index;
    turtle.setPreviewPath(Path.from(snapshots[index].turtlePath));
  }
  void showLive() {
    if (snapshots.isEmpty) return;
    selectedSnapshotIndex = snapshots.length - 1;
    turtle.setPreviewPath(null);
  }
  void visit(String blockId) {
    events.add(AnyamTraceEvent(step: events.length + 1, blockId: blockId));
  }
  void recordVariable(String blockId, String name, num value, int step) {
    variables[name] = value;
    variableEvents.add(AnyamVariableEvent(
      step: step, blockId: blockId, name: name, value: value,
    ));
    captureSnapshot(blockId, step);
  }
  bool recordDecision(String blockId, String expression, bool result, int step) {
    decisionEvents.add(AnyamDecisionEvent(
      step: step, blockId: blockId, expression: expression, result: result,
    ));
    captureSnapshot(blockId, step);
    return result;
  }
  void recordLoop(String blockId, int iteration, int total, int step) {
    loopEvents.add(AnyamLoopEvent(
      step: step, blockId: blockId, iteration: iteration, total: total,
    ));
    captureSnapshot(blockId, step);
  }
  void reset() {
    events.clear();
    variables.clear();
    variableEvents.clear();
    decisionEvents.clear();
    loopEvents.clear();
    snapshots.clear();
    selectedSnapshotIndex = 0;
    turtle.setPreviewPath(null);
    turtle.reset();
  }
}

class AnyamTurtle extends CustomPainter {
  final Path _path = Path();
  Path? _previewPath;
  Path get path => _path;
  void setPreviewPath(Path? path) { _previewPath = path; }
  double _x = 0, _y = 0, _heading = 0;
  AnyamTurtle() { _path.moveTo(0, 0); }
  void move(num distance) {
    final radians = _heading * math.pi / 180;
    _x += math.cos(radians) * distance;
    _y += math.sin(radians) * distance;
    penDown ? _path.lineTo(_x, _y) : _path.moveTo(_x, _y);
  }
  bool penDown = true;
  void turn(num degrees) { _heading += degrees; }
  void reset() { penDown = true; _path.reset(); _x = 0; _y = 0; _heading = 0; _path.moveTo(0, 0); }
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.drawPath(_previewPath ?? _path, Paint()
      ..color = const Color(0xFF3949AB)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3);
    canvas.restore();
  }
  @override
  bool shouldRepaint(covariant AnyamTurtle oldDelegate) => true;
}
''',
  },
  '  ',
  indentBody: false,
  supportedFeatures: {
    CodegenFeature.movement,
    CodegenFeature.variables,
    CodegenFeature.binaryExpressions,
    CodegenFeature.conditionals,
    CodegenFeature.repeat,
    CodegenFeature.customOperations,
    CodegenFeature.eventHandlers,
  },
);
