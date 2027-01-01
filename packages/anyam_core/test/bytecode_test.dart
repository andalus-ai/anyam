import 'package:anyam_core/anyam_core.dart';
import 'package:flutter_test/flutter_test.dart';

class RecordingTurtle implements Turtle {
  final moves = <num>[];
  final turns = <num>[];
  final messages = <String>[];

  @override
  void move(num steps) => moves.add(steps);

  @override
  void turn(num degrees) => turns.add(degrees);

  @override
  void say(String text) => messages.add(text);

  @override
  Map<String, Object> get state => const {};
}

void main() {
  group('bytecode compiler', () {
    test('emits deterministic instructions with source block IDs', () {
      final compiler = BytecodeCompiler();
      final statements = <Stmt>[
        Move('move-1', NumLit(12)),
        If(
          'if-1',
          Compare(NumLit(1), '<', NumLit(2)),
          [Turn('turn-1', NumLit(90))],
          [Move('move-else', NumLit(3))],
        ),
      ];

      final first = compiler.compile(statements);
      final second = compiler.compile(statements);

      expect(
        first.instructions.map((instruction) => instruction.op),
        second.instructions.map((instruction) => instruction.op),
      );
      expect(
        first.instructions.map((instruction) => instruction.blockId),
        second.instructions.map((instruction) => instruction.blockId),
      );
      expect(first.instructions.first.blockId, 'move-1');
      expect(first.instructions[1].jumpTarget, 4);
    });

    test('records nested source spans across structured bytecode', () {
      final program = BytecodeCompiler().compile([
        Repeat('outer-repeat', NumLit(2), [
          If('inner-if', Compare(NumLit(1), '<', NumLit(2)), [
            Move('nested-move', NumLit(3)),
          ], []),
        ]),
        Turn('after-repeat', NumLit(90)),
      ]);

      final loopEnter = program.instructions.first;
      expect(loopEnter.sourceSpans.map((span) => span.blockId), [
        'outer-repeat',
      ]);
      expect(loopEnter.sourceSpans.single.start, 0);
      expect(loopEnter.sourceSpans.single.endExclusive, 4);

      final nestedMove = program.instructions[2];
      expect(nestedMove.sourceSpans.map((span) => span.blockId), [
        'outer-repeat',
        'inner-if',
        'nested-move',
      ]);
      expect(nestedMove.sourceSpans.last.start, 2);
      expect(nestedMove.sourceSpans.last.endExclusive, 3);
      expect(
        program.instructions.last.sourceSpans.single.blockId,
        'after-repeat',
      );
    });

    test('rejects out-of-range jump targets', () {
      expect(
        () => BytecodeProgram([
          BytecodeInstruction(
            op: BytecodeOp.jump,
            blockId: 'jump',
            jumpTarget: 2,
          ),
        ]),
        throwsFormatException,
      );
    });

    test('rejects unbalanced loop instructions', () {
      expect(
        () => BytecodeProgram([
          BytecodeInstruction(
            op: BytecodeOp.loopEnter,
            blockId: 'repeat',
            expression: NumLit(2),
            jumpTarget: 1,
          ),
        ]),
        throwsFormatException,
      );
    });

    test('rejects mismatched loop boundaries', () {
      expect(
        () => BytecodeProgram([
          BytecodeInstruction(
            op: BytecodeOp.loopEnter,
            blockId: 'outer',
            expression: NumLit(2),
            jumpTarget: 1,
          ),
          BytecodeInstruction(
            op: BytecodeOp.loopNext,
            blockId: 'inner',
            loopStart: 0,
          ),
        ]),
        throwsFormatException,
      );
    });

    test('rejects unsupported expression operators before execution', () {
      expect(
        () => BytecodeCompiler().compile([
          Move('invalid-expression', Binary(NumLit(2), '/', NumLit(1))),
        ]),
        throwsFormatException,
      );
    });

    test('rejects unsupported comparison operators before execution', () {
      expect(
        () => BytecodeCompiler().compile([
          If('invalid-condition', Compare(NumLit(1), '!=', NumLit(2)), [
            Move('move', NumLit(1)),
          ], []),
        ]),
        throwsFormatException,
      );
    });

    test('flattens nested repeat and conditional control flow', () {
      final program = BytecodeCompiler().compile([
        Repeat('repeat', NumLit(3), [
          Assign('increment', 'count', NumLit(1), add: true),
          If(
            'condition',
            Compare(VarRef('count'), '<', NumLit(2)),
            [Move('move', NumLit(5))],
            [Turn('turn', NumLit(90))],
          ),
        ]),
      ]);

      expect(program.instructions.map((i) => i.op), [
        BytecodeOp.loopEnter,
        BytecodeOp.assign,
        BytecodeOp.jumpIfFalse,
        BytecodeOp.move,
        BytecodeOp.jump,
        BytecodeOp.turn,
        BytecodeOp.loopNext,
      ]);
      expect(program.instructions.first.jumpTarget, 7);
    });
  });

  group('VM execution context', () {
    test('exposes nested source frames, loop progress, and live variables', () {
      final program = BytecodeCompiler().compile([
        Repeat('outer-loop', NumLit(2), [
          Assign('counter', 'count', NumLit(1), add: true),
          If('nested-if', Compare(VarRef('count'), '<', NumLit(3)), [
            Move('nested-move', NumLit(4)),
          ], []),
        ]),
      ]);
      final machine = AnyamMachine(program, RecordingTurtle());

      machine.step(); // enter repeat; next PC is the assignment
      expect(machine.executionFrames.map((frame) => frame.blockId), [
        'outer-loop',
        'counter',
      ]);
      expect(machine.executionFrames.first.kind, 'loop');
      expect(machine.executionFrames.first.iteration, 1);
      expect(machine.executionFrames.first.totalIterations, 2);

      machine.step(); // assign count
      expect(machine.variables['count'], 1);
      expect(machine.executionFrames.map((frame) => frame.blockId), [
        'outer-loop',
        'nested-if',
      ]);

      machine.step(); // evaluate if; next PC is nested move
      expect(machine.executionFrames.map((frame) => frame.blockId), [
        'outer-loop',
        'nested-if',
        'nested-move',
      ]);

      machine.step(); // nested move
      machine.step(); // loopNext; advance to iteration two
      expect(machine.executionFrames.first.blockId, 'outer-loop');
      expect(machine.executionFrames.first.iteration, 2);
      expect(machine.executionFrames.last.blockId, 'counter');
    });
  });

  group('BytecodeProgram immutability', () {
    test('freezes instruction arguments when creating a program', () {
      final arguments = <String, Expr>{'value': NumLit(7)};
      final instruction = BytecodeInstruction(
        op: BytecodeOp.custom,
        blockId: 'custom',
        name: 'test.capture',
        arguments: arguments,
      );
      final program = BytecodeProgram([instruction]);
      final signature = program.signature;

      arguments['value'] = NumLit(99);
      expect(program.signature, signature);
      expect(
        program.instructions.single.arguments['value']?.toJson(),
        NumLit(7).toJson(),
      );
      expect(
        () => program.instructions.single.arguments['value'] = NumLit(12),
        throwsUnsupportedError,
      );
    });

    test('does not expose a mutable instruction list', () {
      final program = BytecodeCompiler().compile([Move('move', NumLit(1))]);

      expect(
        () => program.instructions.add(
          BytecodeInstruction(
            op: BytecodeOp.turn,
            blockId: 'turn',
            expression: NumLit(90),
          ),
        ),
        throwsUnsupportedError,
      );
    });
  });

  group('AnyamMachine', () {
    test('captures an immutable operation registration per machine', () {
      final original = Op(
        (_, __) {},
        const {},
        semanticVersion: '1.0.0',
        effect: OpEffect.pure,
        deterministic: true,
      );
      final replacement = Op(
        (_, __) {},
        const {},
        semanticVersion: '2.0.0',
        effect: OpEffect.pure,
        deterministic: true,
      );
      final operations = <String, Op>{'example.op': original};
      final machine = AnyamMachine(
        BytecodeCompiler().compile([]),
        RecordingTurtle(),
        ops: operations,
      );

      operations['example.op'] = replacement;

      expect(machine.ops['example.op'], same(original));
      expect(
        () => machine.ops['example.other'] = original,
        throwsUnsupportedError,
      );
    });

    test('completes an empty instruction stream without emitting a trace', () {
      final machine = AnyamMachine(
        BytecodeCompiler().compile([]),
        RecordingTurtle(),
      );

      expect(machine.step(), MachineStatus.completed);
      expect(machine.trace, isEmpty);
      expect(machine.stepsExecuted, 0);
    });
    test('step executes at most one instruction and can resume', () {
      final turtle = RecordingTurtle();
      final machine = AnyamMachine(
        BytecodeCompiler().compile([
          Assign('set', 'x', NumLit(1), add: false),
          Move('move', NumLit(8)),
        ]),
        turtle,
      );

      expect(machine.step(), MachineStatus.paused);
      expect(machine.stepsExecuted, 1);
      expect(machine.programCounter, 1);
      expect(machine.variables['x'], 1);
      expect(turtle.moves, isEmpty);

      machine.resume();
      expect(machine.status, MachineStatus.ready);
      expect(machine.step(), MachineStatus.completed);
      expect(machine.stepsExecuted, 2);
      expect(turtle.moves, [8]);
    });

    test('snapshot restores program counter, variables, and loop frames', () {
      final program = BytecodeCompiler().compile([
        Repeat('repeat', NumLit(3), [
          Assign('increment', 'count', NumLit(1), add: true),
          Move('move', NumLit(4)),
        ]),
      ]);
      final original = AnyamMachine(program, RecordingTurtle());

      original.step(); // loopEnter
      original.step(); // assign in first iteration
      final snapshot = original.snapshot();

      final restoredTurtle = RecordingTurtle();
      final restored = AnyamMachine(program, restoredTurtle);
      restored.restore(snapshot);
      expect(restored.programCounter, snapshot.programCounter);
      expect(restored.variables['count'], 1);
      expect(restored.snapshot().loopFrames, hasLength(1));

      expect(restored.run(), MachineStatus.completed);
      expect(restored.variables['count'], 3);
      expect(restoredTurtle.moves, [4, 4, 4]);
    });

    test('executes if/else and reports missing custom operations', () {
      final turtle = RecordingTurtle();
      final observedTrace = <MachineTraceEvent>[];
      final machine = AnyamMachine(
        BytecodeCompiler().compile([
          If(
            'if',
            Compare(NumLit(3), '>', NumLit(1)),
            [Move('then', NumLit(2))],
            [Turn('else', NumLit(90))],
          ),
          Custom('custom', 'missing.operation', const {}),
        ]),
        turtle,
        onTrace: observedTrace.add,
      );

      expect(machine.run(), MachineStatus.failed);
      expect(turtle.moves, [2]);
      expect(turtle.turns, isEmpty);
      expect(machine.diagnostic?.code, 'unknown_runtime_operation');
      expect(machine.diagnostic?.blockId, 'custom');
      // 0 branch, 1 then, 2 jump over else, 3 else, 4 custom
      expect(machine.diagnostic?.instructionIndex, 4);
      expect(machine.diagnostic?.op, BytecodeOp.custom);
      expect(observedTrace, hasLength(4));
      expect(observedTrace.map((event) => event.blockId), [
        'if',
        'then',
        'if',
        'custom',
      ]);
      expect(observedTrace.map((event) => event.pc), [0, 1, 2, 4]);
    });

    test('rejects a snapshot from a different bytecode program', () {
      final compiler = BytecodeCompiler();
      final first = AnyamMachine(
        compiler.compile([Move('first', NumLit(1))]),
        RecordingTurtle(),
      );
      final snapshot = first.snapshot();
      final second = AnyamMachine(
        compiler.compile([Move('second', NumLit(1))]),
        RecordingTurtle(),
      );

      expect(() => second.restore(snapshot), throwsArgumentError);
    });

    test('enforces instruction limit', () {
      final machine = AnyamMachine(
        BytecodeCompiler().compile([
          Repeat('repeat', NumLit(10), [Move('move', NumLit(1))]),
        ]),
        RecordingTurtle(),
        maxSteps: 2,
      );

      expect(machine.run(), MachineStatus.failed);
      expect(machine.diagnostic?.code, 'step_limit_exceeded');
    });

    test(
      'matches interpreter results for variables, nested control flow, and effects',
      () async {
        final program = <Stmt>[
          Assign('set-count', 'count', NumLit(2), add: false),
          Repeat('repeat-three', NumLit(3), [
            Assign('increment-count', 'count', NumLit(1), add: true),
            If(
              'check-count',
              Compare(VarRef('count'), '>', NumLit(3)),
              [Move('move-count', VarRef('count'))],
              [Turn('turn-fallback', NumLit(90))],
            ),
          ]),
          Move('move-final', Binary(VarRef('count'), '*', NumLit(2))),
          Custom('say-count', 'test.say', {'value': VarRef('count')}),
        ];
        final interpreterTurtle = RecordingTurtle();
        final machineTurtle = RecordingTurtle();
        final interpreter = Interpreter(interpreterTurtle, (_) async => true, {
          'test.say': Op(
            (turtle, args) => turtle.say(args['value'].toString()),
            const {},
          ),
        });
        final machine = AnyamMachine(
          BytecodeCompiler().compile(program),
          machineTurtle,
          ops: {
            'test.say': Op(
              (turtle, args) => turtle.say(args['value'].toString()),
              const {},
            ),
          },
        );

        expect(await interpreter.run(program), isTrue);
        expect(machine.run(), MachineStatus.completed);
        expect(machine.variables, interpreter.variables);
        expect(machineTurtle.moves, interpreterTurtle.moves);
        expect(machineTurtle.turns, interpreterTurtle.turns);
        expect(machineTurtle.messages, interpreterTurtle.messages);
        expect(machineTurtle.moves, [4, 5, 10]);
        expect(machineTurtle.turns, [90]);
        expect(machineTurtle.messages, ['5']);
      },
    );
  });
}
