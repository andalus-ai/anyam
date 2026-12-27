import 'dart:convert';

import 'ir.dart';
import 'language.dart';

/// Operations emitted by [BytecodeCompiler].
enum BytecodeOp {
  move,
  turn,
  assign,
  custom,
  jumpIfFalse,
  jump,
  loopEnter,
  loopNext,
}

/// One immutable instruction. [blockId] maps execution back to its source block.
class BytecodeInstruction {
  const BytecodeInstruction({
    required this.op,
    required this.blockId,
    this.expression,
    this.condition,
    this.name,
    this.add = false,
    this.arguments = const {},
    this.jumpTarget,
    this.loopStart,
  });

  final BytecodeOp op;
  final String blockId;
  final Expr? expression;
  final Compare? condition;
  final String? name;
  final bool add;
  final Map<String, Expr> arguments;
  final int? jumpTarget;
  final int? loopStart;

  BytecodeInstruction withJumpTarget(int target) => BytecodeInstruction(
        op: op,
        blockId: blockId,
        expression: expression,
        condition: condition,
        name: name,
        add: add,
        arguments: arguments,
        jumpTarget: target,
        loopStart: loopStart,
      );
}

/// Immutable, deterministic instruction stream for one compiled program.
class BytecodeProgram {
  factory BytecodeProgram(Iterable<BytecodeInstruction> instructions) {
    // Freeze each instruction's argument map as well as the outer list. A
    // caller may have constructed an instruction with a mutable map; retaining
    // that map would let the executable program change after its signature was
    // calculated.
    final immutable = List<BytecodeInstruction>.unmodifiable([
      for (final instruction in instructions)
        BytecodeInstruction(
          op: instruction.op,
          blockId: instruction.blockId,
          expression: instruction.expression,
          condition: instruction.condition,
          name: instruction.name,
          add: instruction.add,
          arguments: Map.unmodifiable(instruction.arguments),
          jumpTarget: instruction.jumpTarget,
          loopStart: instruction.loopStart,
        ),
    ]);
    _validate(immutable);
    return BytecodeProgram._(immutable, _signature(immutable));
  }


  static void _validate(List<BytecodeInstruction> instructions) {
    final loopStack = <int>[];

    Never invalid(int index, String message) {
      final blockId = instructions[index].blockId;
      throw FormatException(
        'Invalid bytecode at instruction $index (block "$blockId"): $message',
      );
    }

    void validateExpression(Expr expression, int index) {
      switch (expression) {
        case NumLit():
        case VarRef():
          return;
        case Binary(:final left, :final op, :final right):
          if (!const {'+', '-', '*'}.contains(op)) {
            invalid(index, 'unsupported binary operator "$op".');
          }
          validateExpression(left, index);
          validateExpression(right, index);
      }
    }

    void validateCondition(Compare condition, int index) {
      if (!const {'<', '>', '=='}.contains(condition.op)) {
        invalid(index, 'unsupported comparison operator "${condition.op}".');
      }
      validateExpression(condition.left, index);
      validateExpression(condition.right, index);
    }

    void validateTarget(int index, int? target, String field) {
      if (target == null) invalid(index, '$field is required.');
      if (target < 0 || target > instructions.length) {
        invalid(index, '$field $target is outside the program bounds.');
      }
    }

    for (var index = 0; index < instructions.length; index++) {
      final instruction = instructions[index];
      switch (instruction.op) {
        case BytecodeOp.move:
        case BytecodeOp.turn:
          if (instruction.expression == null) {
            invalid(index, 'expression is required for ${instruction.op.name}.');
          }
          validateExpression(instruction.expression!, index);
        case BytecodeOp.assign:
          if (instruction.expression == null || instruction.name == null ||
              instruction.name!.isEmpty) {
            invalid(index, 'assign requires an expression and a non-empty name.');
          }
          validateExpression(instruction.expression!, index);
        case BytecodeOp.custom:
          if (instruction.name == null || instruction.name!.isEmpty) {
            invalid(index, 'custom operation requires a non-empty name.');
          }
          for (final expression in instruction.arguments.values) {
            validateExpression(expression, index);
          }
        case BytecodeOp.jumpIfFalse:
          if (instruction.condition == null) {
            invalid(index, 'condition is required for jumpIfFalse.');
          }
          validateCondition(instruction.condition!, index);
          validateTarget(index, instruction.jumpTarget, 'jumpTarget');
        case BytecodeOp.jump:
          validateTarget(index, instruction.jumpTarget, 'jumpTarget');
        case BytecodeOp.loopEnter:
          if (instruction.expression == null) {
            invalid(index, 'expression is required for loopEnter.');
          }
          validateExpression(instruction.expression!, index);
          validateTarget(index, instruction.jumpTarget, 'jumpTarget');
          loopStack.add(index);
        case BytecodeOp.loopNext:
          final loopStart = instruction.loopStart;
          if (loopStart == null) invalid(index, 'loopStart is required.');
          if (loopStack.isEmpty || loopStack.last != loopStart) {
            invalid(index, 'loopNext must close the innermost open loop.');
          }
          final enter = instructions[loopStart];
          if (enter.op != BytecodeOp.loopEnter ||
              enter.jumpTarget != index + 1) {
            invalid(index, 'loopEnter must target the instruction after loopNext.');
          }
          loopStack.removeLast();
      }
    }

    if (loopStack.isNotEmpty) {
      final index = loopStack.last;
      invalid(index, 'loopEnter has no matching loopNext.');
    }
  }

  BytecodeProgram._(this.instructions, this.signature);

  final List<BytecodeInstruction> instructions;

  /// Stable identity used to reject snapshots from a different instruction
  /// stream, even when both programs happen to have the same instruction count.
  final String signature;

  static String _signature(Iterable<BytecodeInstruction> instructions) =>
      jsonEncode([
        for (final instruction in instructions)
          {
            'op': instruction.op.name,
            'blockId': instruction.blockId,
            'expression': instruction.expression?.toJson(),
            'condition': instruction.condition?.toJson(),
            'name': instruction.name,
            'add': instruction.add,
            'arguments': {
              for (final entry in instruction.arguments.entries)
                entry.key: entry.value.toJson(),
            },
            'jumpTarget': instruction.jumpTarget,
            'loopStart': instruction.loopStart,
          }
      ]);
}

/// Lowers structured IR into flat control-flow instructions.
class BytecodeCompiler {
  BytecodeProgram compile(List<Stmt> statements) {
    final code = <BytecodeInstruction>[];
    _compileStatements(statements, code);
    return BytecodeProgram(code);
  }

  void _compileStatements(
      List<Stmt> statements, List<BytecodeInstruction> code) {
    for (final statement in statements) {
      switch (statement) {
        case Move():
          code.add(BytecodeInstruction(
            op: BytecodeOp.move,
            blockId: statement.blockId,
            expression: statement.steps,
          ));
        case Turn():
          code.add(BytecodeInstruction(
            op: BytecodeOp.turn,
            blockId: statement.blockId,
            expression: statement.degrees,
          ));
        case Assign():
          code.add(BytecodeInstruction(
            op: BytecodeOp.assign,
            blockId: statement.blockId,
            expression: statement.value,
            name: statement.name,
            add: statement.add,
          ));
        case Custom():
          code.add(BytecodeInstruction(
            op: BytecodeOp.custom,
            blockId: statement.blockId,
            name: statement.op,
            arguments: Map.unmodifiable(statement.args),
          ));
        case If():
          final branchIndex = code.length;
          code.add(BytecodeInstruction(
            op: BytecodeOp.jumpIfFalse,
            blockId: statement.blockId,
            condition: statement.condition,
          ));
          _compileStatements(statement.then, code);
          if (statement.orElse.isEmpty) {
            code[branchIndex] =
                code[branchIndex].withJumpTarget(code.length);
          } else {
            final endJumpIndex = code.length;
            code.add(BytecodeInstruction(
              op: BytecodeOp.jump,
              blockId: statement.blockId,
            ));
            code[branchIndex] =
                code[branchIndex].withJumpTarget(code.length);
            _compileStatements(statement.orElse, code);
            code[endJumpIndex] =
                code[endJumpIndex].withJumpTarget(code.length);
          }
        case Repeat():
          final enterIndex = code.length;
          code.add(BytecodeInstruction(
            op: BytecodeOp.loopEnter,
            blockId: statement.blockId,
            expression: statement.count,
          ));
          _compileStatements(statement.body, code);
          code.add(BytecodeInstruction(
            op: BytecodeOp.loopNext,
            blockId: statement.blockId,
            loopStart: enterIndex,
          ));
          code[enterIndex] =
              code[enterIndex].withJumpTarget(code.length);
      }
    }
  }
}

enum MachineStatus { ready, running, paused, completed, failed }

class MachineTraceEvent {
  const MachineTraceEvent({
    required this.step,
    required this.pc,
    required this.blockId,
    required this.op,
  });

  final int step;
  final int pc;
  final String blockId;
  final BytecodeOp op;
}

class MachineDiagnostic {
  const MachineDiagnostic({
    required this.code,
    required this.message,
    required this.blockId,
    required this.step,
    required this.instructionIndex,
    required this.op,
  });

  final String code;
  final String message;
  final String blockId;
  final int step;
  final int instructionIndex;
  final BytecodeOp op;
}

class LoopFrame {
  const LoopFrame({
    required this.loopStart,
    required this.remaining,
    required this.total,
    required this.blockId,
  });

  final int loopStart;
  final int remaining;
  final int total;
  final String blockId;

  LoopFrame decrement() => LoopFrame(
        loopStart: loopStart,
        remaining: remaining - 1,
        total: total,
        blockId: blockId,
      );
}

/// Complete VM-owned state at an instruction boundary.
class MachineSnapshot {
  MachineSnapshot({
    required this.programSignature,
    required this.programCounter,
    required Map<String, num> variables,
    required List<LoopFrame> loopFrames,
    required this.status,
    required this.stepsExecuted,
    required List<MachineTraceEvent> trace,
    this.diagnostic,
  })  : variables = Map.unmodifiable(variables),
        loopFrames = List.unmodifiable(loopFrames),
        trace = List.unmodifiable(trace);

  final String programSignature;
  final int programCounter;
  final Map<String, num> variables;
  final List<LoopFrame> loopFrames;
  final MachineStatus status;
  final int stepsExecuted;
  final List<MachineTraceEvent> trace;
  final MachineDiagnostic? diagnostic;
}

/// Executes one bytecode instruction per [step] call.
///
/// The host supplies turtle capabilities and registered extension operations.
/// Snapshots restore VM state only; external host effects require a separate
/// host snapshot/restore contract.
class AnyamMachine {
  AnyamMachine(
    this.program,
    this.turtle, {
    this.ops = const {},
    this.maxSteps = 5000,
    this.onTrace,
  });

  final BytecodeProgram program;
  final Turtle turtle;
  final Map<String, Op> ops;
  final int maxSteps;

  /// Receives each instruction visit synchronously, before it executes.
  final void Function(MachineTraceEvent event)? onTrace;

  final variables = <String, num>{};
  final _loopFrames = <LoopFrame>[];
  final trace = <MachineTraceEvent>[];

  int programCounter = 0;
  int stepsExecuted = 0;
  MachineStatus status = MachineStatus.ready;
  MachineDiagnostic? diagnostic;

  num _eval(Expr expression) => switch (expression) {
        NumLit(:final value) => value,
        VarRef(:final name) => variables[name] ?? 0,
        Binary(:final left, :final op, :final right) => switch (op) {
            '+' => _eval(left) + _eval(right),
            '-' => _eval(left) - _eval(right),
            _ => _eval(left) * _eval(right),
          },
      };

  bool _evalCondition(Compare condition) {
    final left = _eval(condition.left);
    final right = _eval(condition.right);
    return switch (condition.op) {
      '<' => left < right,
      '>' => left > right,
      '==' => left == right,
      _ => left == right,
    };
  }

  /// Executes at most one instruction and yields in [MachineStatus.paused].
  MachineStatus step() {
    if (status == MachineStatus.completed || status == MachineStatus.failed) {
      return status;
    }
    if (programCounter >= program.instructions.length) {
      status = MachineStatus.completed;
      return status;
    }
    final instruction = program.instructions[programCounter];
    if (stepsExecuted >= maxSteps) {
      diagnostic = MachineDiagnostic(
        code: 'step_limit_exceeded',
        message: 'Execution stopped after $maxSteps instructions.',
        blockId: instruction.blockId,
        step: stepsExecuted,
        instructionIndex: programCounter,
        op: instruction.op,
      );
      status = MachineStatus.failed;
      return status;
    }

    final currentPc = programCounter;
    stepsExecuted++;
    final event = MachineTraceEvent(
      step: stepsExecuted,
      pc: currentPc,
      blockId: instruction.blockId,
      op: instruction.op,
    );
    trace.add(event);
    onTrace?.call(event);

    try {
      switch (instruction.op) {
        case BytecodeOp.move:
          turtle.move(_eval(instruction.expression!));
          programCounter++;
        case BytecodeOp.turn:
          turtle.turn(_eval(instruction.expression!));
          programCounter++;
        case BytecodeOp.assign:
          final value = _eval(instruction.expression!);
          final name = instruction.name!;
          variables[name] =
              (instruction.add ? variables[name] ?? 0 : 0) + value;
          programCounter++;
        case BytecodeOp.custom:
          final operation = ops[instruction.name];
          if (operation == null) {
            throw StateError(
                'No runtime implementation is registered for "${instruction.name}".');
          }
          operation.run(turtle, {
            for (final entry in instruction.arguments.entries)
              entry.key: _eval(entry.value),
          });
          programCounter++;
        case BytecodeOp.jumpIfFalse:
          programCounter = _evalCondition(instruction.condition!)
              ? programCounter + 1
              : instruction.jumpTarget!;
        case BytecodeOp.jump:
          programCounter = instruction.jumpTarget!;
        case BytecodeOp.loopEnter:
          final count = _eval(instruction.expression!).toInt();
          if (count <= 0) {
            programCounter = instruction.jumpTarget!;
          } else {
            _loopFrames.add(LoopFrame(
              loopStart: programCounter,
              remaining: count,
              total: count,
              blockId: instruction.blockId,
            ));
            programCounter++;
          }
        case BytecodeOp.loopNext:
          if (_loopFrames.isEmpty ||
              _loopFrames.last.loopStart != instruction.loopStart) {
            throw StateError('Loop stack is inconsistent.');
          }
          final frame = _loopFrames.last.decrement();
          if (frame.remaining > 0) {
            _loopFrames[_loopFrames.length - 1] = frame;
            programCounter = instruction.loopStart! + 1;
          } else {
            _loopFrames.removeLast();
            programCounter++;
          }
      }
      status = programCounter >= program.instructions.length
          ? MachineStatus.completed
          : MachineStatus.paused;
    } catch (error) {
      diagnostic = MachineDiagnostic(
        code: instruction.op == BytecodeOp.custom &&
                ops[instruction.name] == null
            ? 'unknown_runtime_operation'
            : 'runtime_error',
        message: 'Execution failed: $error',
        blockId: instruction.blockId,
        step: stepsExecuted,
        instructionIndex: currentPc,
        op: instruction.op,
      );
      status = MachineStatus.failed;
    }
    return status;
  }

  /// Continues from the current program counter until completion or failure.
  MachineStatus run() {
    if (status == MachineStatus.completed || status == MachineStatus.failed) {
      return status;
    }
    status = MachineStatus.running;
    while (status == MachineStatus.running) {
      if (programCounter >= program.instructions.length) {
        status = MachineStatus.completed;
      } else {
        _executeForRun();
      }
    }
    return status;
  }

  void _executeForRun() {
    // Reuse the exact one-instruction transition, then keep running unless it
    // reached a terminal state. step() itself always yields as paused.
    final result = step();
    if (result == MachineStatus.paused) status = MachineStatus.running;
  }

  /// Explicitly marks a ready/paused machine as ready to continue.
  void resume() {
    if (status == MachineStatus.paused) status = MachineStatus.ready;
  }

  MachineSnapshot snapshot() => MachineSnapshot(
        programSignature: program.signature,
        programCounter: programCounter,
        variables: variables,
        loopFrames: _loopFrames,
        status: status,
        stepsExecuted: stepsExecuted,
        trace: trace,
        diagnostic: diagnostic,
      );

  /// Restores all VM-owned state. Does not rewind turtle/extension side effects.
  void restore(MachineSnapshot snapshot) {
    if (snapshot.programSignature != program.signature) {
      throw ArgumentError('Snapshot belongs to a different bytecode program.');
    }
    if (snapshot.programCounter < 0 ||
        snapshot.programCounter > program.instructions.length) {
      throw ArgumentError.value(
          snapshot.programCounter, 'snapshot.programCounter');
    }
    programCounter = snapshot.programCounter;
    variables
      ..clear()
      ..addAll(snapshot.variables);
    _loopFrames
      ..clear()
      ..addAll(snapshot.loopFrames);
    status = snapshot.status;
    stepsExecuted = snapshot.stepsExecuted;
    trace
      ..clear()
      ..addAll(snapshot.trace);
    diagnostic = snapshot.diagnostic;
  }
}
