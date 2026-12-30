import 'bytecode.dart' show BytecodeOp;
import 'ir.dart';
import 'language.dart';

/// One interpreter visit, linked back to its source workspace block.
class RuntimeTraceEvent {
  const RuntimeTraceEvent(
      {required this.step,
      required this.blockId,
      this.instructionIndex,
      this.op});
  final int? instructionIndex; // set when the VM ran it
  final BytecodeOp? op;
  final int step;
  final String blockId;
}

/// A runtime failure that can be shown and navigated to by the editor.
class RuntimeDiagnostic {
  const RuntimeDiagnostic({
    required this.code,
    required this.message,
    required this.blockId,
    required this.step,
    this.instructionIndex,
    this.op,
  });
  final int? instructionIndex;
  final BytecodeOp? op;
  final String code;
  final String message;
  final String blockId;
  final int step;
}

class Interpreter {
  Interpreter(this.turtle, this.onStep, [this.ops = const {}, this.onTrace]);
  final Map<String, Op> ops;
  final Turtle turtle;

  /// Highlights a block and waits. Return false to stop execution.
  final Future<bool> Function(String blockId) onStep;

  /// Receives each visit synchronously, before the interpreter executes it.
  final void Function(RuntimeTraceEvent event)? onTrace;

  final _vars = <String, num>{};

  /// Read-only view of the interpreter's current numeric variables.
  Map<String, num> get variables => Map.unmodifiable(_vars);

  final trace = <RuntimeTraceEvent>[];
  RuntimeDiagnostic? diagnostic;
  int stepsExecuted = 0;
  static const maxSteps = 5000;

  num _eval(Expr e) => switch (e) {
        NumLit(:final value) => value,
        VarRef(:final name) => _vars[name] ?? 0,
        Binary(:final left, :final op, :final right) => switch (op) {
            '+' => _eval(left) + _eval(right),
            '-' => _eval(left) - _eval(right),
            _ => _eval(left) * _eval(right),
          },
      };

  Future<bool> _visit(String blockId) async {
    if (stepsExecuted >= maxSteps) {
      diagnostic = RuntimeDiagnostic(
        code: 'step_limit_exceeded',
        message: 'Execution stopped after $maxSteps steps to prevent an infinite loop.',
        blockId: blockId,
        step: stepsExecuted,
      );
      return false;
    }
    final event = RuntimeTraceEvent(step: ++stepsExecuted, blockId: blockId);
    trace.add(event);
    onTrace?.call(event);
    return onStep(blockId);
  }

  Future<bool> run(List<Stmt> body) async {
    for (final s in body) {
      if (!await _visit(s.blockId)) return false;
      try {
        switch (s) {
          case Move():
            turtle.move(_eval(s.steps));
          case Turn():
            turtle.turn(_eval(s.degrees));
          case Assign():
            _vars[s.name] = (s.add ? _vars[s.name] ?? 0 : 0) + _eval(s.value);
          case If():
            final c = s.condition;
            final a = _eval(c.left), b = _eval(c.right);
            final yes = switch (c.op) { '<' => a < b, '>' => a > b, _ => a == b };
            if (!await run(yes ? s.then : s.orElse)) return false;
          case Custom():
            final op = ops[s.op];
            if (op == null) {
              diagnostic = RuntimeDiagnostic(
                code: 'unknown_runtime_operation',
                message: 'No runtime implementation is registered for "${s.op}".',
                blockId: s.blockId,
                step: stepsExecuted,
              );
              return false;
            }
            op.run(turtle, {
              for (final e in s.args.entries) e.key: _eval(e.value)
            });
          case Repeat():
            final n = _eval(s.count).toInt();
            for (var i = 0; i < n; i++) {
              if (!await _visit(s.blockId)) return false;
              if (!await run(s.body)) return false;
            }
        }
      } catch (error) {
        diagnostic = RuntimeDiagnostic(
          code: 'runtime_error',
          message: 'Execution failed: $error',
          blockId: s.blockId,
          step: stepsExecuted,
        );
        return false;
      }
    }
    return true;
  }
}
