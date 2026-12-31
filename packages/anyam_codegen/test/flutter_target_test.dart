import 'package:anyam_codegen/anyam_codegen.dart';
import 'package:anyam_core/anyam_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('generates a traceable Flutter runtime from Anyam IR', () {
    final program = Program([
      Assign('set-steps', 'steps', NumLit(12), add: false),
      Assign('increment-steps', 'steps', NumLit(2), add: true),
      Repeat('repeat-draw', NumLit(3), [
        Move('move-forward', VarRef('steps')),
        Turn('turn-right', NumLit(90)),
      ]),
      If(
        'if-check',
        Compare(VarRef('steps'), '>', NumLit(0)),
        [Move('move-extra', NumLit(5))],
        [Turn('turn-fallback', NumLit(180))],
      ),
    ]);

    final source = generate(program, 'Flutter');

    expect(source, contains("import 'package:material_ui/material_ui.dart';"));
    expect(source, contains('class AnyamProgram extends StatefulWidget'));
    expect(source, contains('class AnyamTurtle extends CustomPainter'));
    expect(source, contains('num v_steps = 0;'));
    expect(source, contains('v_steps = 12;'));
    expect(source, contains("runtime.variables['steps'] = v_steps;"));
    expect(
      source,
      contains(
        "runtime.recordVariable('set-steps', 'steps', v_steps, controller.steps);",
      ),
    );
    expect(source, contains('v_steps += 2;'));
    expect(
      source,
      contains(
        "runtime.recordVariable('increment-steps', 'steps', v_steps, controller.steps);",
      ),
    );
    expect(
      source,
      contains('for (var i0 = 0, total0 = (3).toInt(); i0 < total0; i0++)'),
    );
    expect(
      source,
      contains(
        "runtime.recordLoop('repeat-draw', i0 + 1, total0, controller.steps);",
      ),
    );
    expect(source, contains('runtime.turtle.move(v_steps);'));
    expect(source, contains('runtime.turtle.turn(90);'));
    expect(
      source,
      contains(
        "if (runtime.recordDecision('if-check', 'v_steps > 0', (v_steps > 0), controller.steps))",
      ),
    );
    expect(source, contains('class AnyamRuntime'));
    expect(
      source,
      contains('class AnyamExecutionController extends ChangeNotifier'),
    );
    expect(source, contains('enum AnyamExecutionStatus'));
    expect(source, contains('class AnyamRuntimeDiagnostic'));
    expect(source, contains('static const int maxSteps = 5000;'));
    expect(source, contains("code: 'step_limit_exceeded'"));
    expect(source, contains("code: 'runtime_error'"));
    expect(source, contains('controller.diagnostic!.message'));
    expect(source, contains('AnyamExecutionStatus.failed'));
    expect(source, contains("child: const Text('Run')"));
    expect(source, contains("child: const Text('Pause')"));
    expect(source, contains("child: const Text('Resume')"));
    expect(source, contains("child: const Text('Step')"));
    expect(source, contains("child: const Text('Reset')"));
    expect(source, contains("beforeStep('move-forward')"));
    expect(source, contains('await Future<void>.delayed(Duration.zero)'));
    expect(source, contains('class AnyamTraceEvent'));
    expect(source, contains('class AnyamVariableEvent'));
    expect(source, contains('class AnyamDecisionEvent'));
    expect(source, contains('class AnyamLoopEvent'));
    expect(source, contains('class AnyamRuntimeSnapshot'));
    expect(source, contains('void captureSnapshot(String blockId, int step)'));
    expect(source, contains('Path.from(turtle.path)'));
    expect(source, contains('void selectSnapshot(int index)'));
    expect(source, contains('void showLive()'));
    expect(source, contains("const Text('Timeline'"));
    expect(source, contains("tooltip: 'Previous state'"));
    expect(source, contains("tooltip: 'Next state'"));
    expect(source, contains("child: const Text('Live')"));
    expect(
      source,
      contains("runtime.captureSnapshot('start', controller.steps);"),
    );
    expect(
      source,
      contains("runtime.captureSnapshot('move-forward', controller.steps);"),
    );

    expect(
      source,
      contains(
        'bool recordDecision(String blockId, String expression, bool result, int step)',
      ),
    );
    expect(
      source,
      contains(
        'void recordLoop(String blockId, int iteration, int total, int step)',
      ),
    );
    expect(source, contains("const Text('Conditions'"));
    expect(source, contains("const Text('Loops'"));
    expect(source, contains('final Map<String, num> variables = {};'));
    expect(
      source,
      contains('final List<AnyamVariableEvent> variableEvents = [];'),
    );
    expect(
      source,
      contains(
        'void recordVariable(String blockId, String name, num value, int step)',
      ),
    );
    expect(source, contains("const Text('Variables'"));
    expect(source, contains("runtime.visit('set-steps');"));
    expect(source, contains("runtime.visit('move-forward');"));
    expect(source, contains("runtime.visit('repeat-draw');"));
    expect(source, contains("runtime.visit('if-check');"));
    expect(source, contains('runtime.events.length'));
    expect(source, contains('runtime.turtle.move(5);'));
    expect(source, contains('else'));
    expect(source, contains('runtime.turtle.turn(180);'));
    expect(source, isNot(contains("package:flutter/material.dart")));
  });

  test('rejects custom operations without a Flutter template', () {
    final program = Program([
      Custom('custom-1', 'extension:blink', {'speed': NumLit(2)}),
    ]);

    expect(
      () => generate(program, 'Flutter'),
      throwsA(isA<CodegenException>()),
    );
  });
}
