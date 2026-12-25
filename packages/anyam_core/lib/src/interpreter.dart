import 'ir.dart';
import 'language.dart';

class Interpreter {
  Interpreter(this.turtle, this.onStep, [this.ops = const {}]);
  final Map<String, Op> ops;
  final Turtle turtle;
  /// Highlights a block and waits. Return false to stop.
  final Future<bool> Function(String blockId) onStep;
  final _vars = <String, num>{};
  var _steps = 0;

  num _eval(Expr e) => switch (e) {
        NumLit(:final value) => value,
        VarRef(:final name) => _vars[name] ?? 0,
        Binary(:final left, :final op, :final right) => switch (op) {
            '+' => _eval(left) + _eval(right),
            '-' => _eval(left) - _eval(right),
            _ => _eval(left) * _eval(right),
          },
      };

  Future<bool> run(List<Stmt> body) async {
    for (final s in body) {
      if (++_steps > 5000 || !await onStep(s.blockId)) return false;
      switch (s) {
        case Move():
          turtle.move(_eval(s.steps));
        case Turn():
          turtle.turn(_eval(s.degrees));
        case Assign():
          _vars[s.name] =
              (s.add ? _vars[s.name] ?? 0 : 0) + _eval(s.value);
        case If():
          final c = s.condition;
          final a = _eval(c.left), b = _eval(c.right);
          final yes = switch (c.op) { '<' => a < b, '>' => a > b, _ => a == b };
          if (!await run(yes ? s.then : s.orElse)) return false;
        case Custom():
          ops[s.op]!.run(turtle,
              {for (final e in s.args.entries) e.key: _eval(e.value)});
        case Repeat():
          final n = _eval(s.count).toInt();
          for (var i = 0; i < n; i++) {
            if (++_steps > 5000 || !await onStep(s.blockId)) return false;
            if (!await run(s.body)) return false;
          }
      }
    }
    return true;
  }
}

