/// Language-neutral program model. No Flutter imports.
sealed class Expr {
  Map<String, Object> toJson();
}

class NumLit extends Expr {
  NumLit(this.value);
  final num value;
  @override
  toJson() => {'type': 'Number', 'value': value};
}

class VarRef extends Expr {
  VarRef(this.name);
  final String name;
  @override
  toJson() => {'type': 'Variable', 'name': name};
}

class Binary extends Expr {
  Binary(this.left, this.op, this.right);
  final Expr left, right;
  final String op; // +, -, *
  @override
  toJson() => {'op': op, 'left': left.toJson(), 'right': right.toJson()};
}

sealed class Stmt {
  Stmt(this.blockId);
  final String blockId; // source map back to the workspace
  Map<String, Object> toJson();
}

class Move extends Stmt {
  Move(super.blockId, this.steps);
  final Expr steps;
  @override
  toJson() => {'type': 'Move', 'blockId': blockId, 'steps': steps.toJson()};
}

class Turn extends Stmt {
  Turn(super.blockId, this.degrees);
  final Expr degrees;
  @override
  toJson() => {'type': 'Turn', 'blockId': blockId, 'degrees': degrees.toJson()};
}

class Assign extends Stmt {
  Assign(super.blockId, this.name, this.value, {required this.add});
  final String name;
  final Expr value;
  final bool add;
  @override
  toJson() =>
      {'type': add ? 'Change' : 'Set', 'blockId': blockId, 'name': name, 'value': value.toJson()};
}

class Repeat extends Stmt {
  Repeat(super.blockId, this.count, this.body);
  final Expr count;
  final List<Stmt> body;
  @override
  toJson() => {
        'type': 'Repeat',
        'blockId': blockId,
        'count': count.toJson(),
        'body': [for (final s in body) s.toJson()],
      };
}

class Program {
  Program(this.body, [this.handlers = const []]);
  final List<Stmt> body;
  final List<EventHandler> handlers;
  Map<String, Object> toJson() => {
        'version': 1,
        'onStart': [for (final s in body) s.toJson()],
        if (handlers.isNotEmpty)
          'on': [
            for (final h in handlers)
              {
                'event': h.event,
                'blockId': h.blockId,
                'body': [for (final s in h.body) s.toJson()]
              }
          ],
      };
}

class Compare {
  Compare(this.left, this.op, this.right);
  final Expr left, right;
  final String op; // <, >, ==
  Map<String, Object> toJson() =>
      {'op': op, 'left': left.toJson(), 'right': right.toJson()};
}

class If extends Stmt {
  If(super.blockId, this.condition, this.then, this.orElse);
  final Compare condition;
  final List<Stmt> then, orElse;
  @override
  toJson() => {
        'type': 'If',
        'blockId': blockId,
        'condition': condition.toJson(),
        'then': [for (final s in then) s.toJson()],
        'else': [for (final s in orElse) s.toJson()],
      };
}

/// An instruction defined by an extension. See [BlockRegistry.ops].
class Custom extends Stmt {
  Custom(super.blockId, this.op, this.args);
  final String op;
  final Map<String, Expr> args;
  @override
  toJson() => {
        'type': op,
        'blockId': blockId,
        'args': {for (final e in args.entries) e.key: e.value.toJson()},
      };
}

class EventHandler {
  EventHandler(this.blockId, this.event, this.body);
  final String blockId, event;
  final List<Stmt> body;
}
