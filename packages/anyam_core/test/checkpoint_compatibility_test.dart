import 'package:anyam_core/anyam_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const analyzer = CheckpointCompatibilityAnalyzer();
  final compiler = BytecodeCompiler();

  group('CheckpointCompatibilityAnalyzer', () {
    test('accepts an identical program and maps active loop frames', () {
      final statements = <Stmt>[
        Repeat('loop', NumLit(2), [Move('move', NumLit(3))]),
        Turn('after', NumLit(90)),
      ];
      final oldProgram = compiler.compile(statements);
      final machine = AnyamMachine(oldProgram, _NoopTurtle());
      machine.step();
      machine.step();
      final result = analyzer.analyze(
        oldProgram: oldProgram,
        newProgram: compiler.compile(statements),
        snapshot: machine.snapshot(),
      );

      expect(result.isCompatible, isTrue);
      expect(result.reason, CheckpointCompatibilityReason.compatible);
      expect(result.programCounter, 2);
      expect(result.loopStartMapping, {0: 0});
    });

    test('accepts edits strictly after a top-level checkpoint', () {
      final oldProgram = compiler.compile([
        Assign('set', 'x', NumLit(1), add: false),
        Move('later', NumLit(5)),
      ]);
      final machine = AnyamMachine(oldProgram, _NoopTurtle())..step();
      final newProgram = compiler.compile([
        Assign('set', 'x', NumLit(1), add: false),
        Move('later', NumLit(99)),
      ]);

      final result = analyzer.analyze(
        oldProgram: oldProgram,
        newProgram: newProgram,
        snapshot: machine.snapshot(),
      );

      expect(result.isCompatible, isTrue);
      expect(result.programCounter, 1);
    });

    test('ignores source IDs and source-span metadata', () {
      final oldProgram = compiler.compile([Move('old-id', NumLit(1))]);
      final newProgram = compiler.compile([Move('new-id', NumLit(1))]);
      final machine = AnyamMachine(oldProgram, _NoopTurtle())..step();

      final result = analyzer.analyze(
        oldProgram: oldProgram,
        newProgram: newProgram,
        snapshot: machine.snapshot(),
      );

      expect(result.isCompatible, isTrue);
    });

    test('rejects a changed executed assignment', () {
      final oldProgram = compiler.compile([
        Assign('set', 'x', NumLit(1), add: false),
        Move('later', NumLit(5)),
      ]);
      final machine = AnyamMachine(oldProgram, _NoopTurtle())..step();
      final newProgram = compiler.compile([
        Assign('set', 'x', NumLit(2), add: false),
        Move('later', NumLit(5)),
      ]);

      final result = analyzer.analyze(
        oldProgram: oldProgram,
        newProgram: newProgram,
        snapshot: machine.snapshot(),
      );

      expect(result.isCompatible, isFalse);
      expect(
        result.reason,
        CheckpointCompatibilityReason.executedPrefixChanged,
      );
    });

    test('rejects insertion before the checkpoint boundary', () {
      final oldProgram = compiler.compile([
        Move('first', NumLit(1)),
        Move('second', NumLit(2)),
      ]);
      final machine = AnyamMachine(oldProgram, _NoopTurtle())..step();
      final newProgram = compiler.compile([
        Turn('inserted', NumLit(90)),
        Move('first', NumLit(1)),
        Move('second', NumLit(2)),
      ]);

      final result = analyzer.analyze(
        oldProgram: oldProgram,
        newProgram: newProgram,
        snapshot: machine.snapshot(),
      );

      expect(result.isCompatible, isFalse);
      expect(
        result.reason,
        CheckpointCompatibilityReason.executedPrefixChanged,
      );
    });

    test('rejects changed branch destinations before a checkpoint', () {
      final oldProgram = compiler.compile([
        If(
          'if',
          Compare(NumLit(1), '<', NumLit(2)),
          [Move('then', NumLit(1))],
          [Turn('else', NumLit(90))],
        ),
        Move('after', NumLit(2)),
      ]);
      final machine = AnyamMachine(oldProgram, _NoopTurtle())..step();
      final newProgram = compiler.compile([
        If(
          'if',
          Compare(NumLit(1), '<', NumLit(2)),
          [Move('then', NumLit(1)), Move('extra', NumLit(3))],
          [Turn('else', NumLit(90))],
        ),
        Move('after', NumLit(2)),
      ]);

      final result = analyzer.analyze(
        oldProgram: oldProgram,
        newProgram: newProgram,
        snapshot: machine.snapshot(),
      );

      expect(result.isCompatible, isFalse);
      expect(
        result.reason,
        CheckpointCompatibilityReason.executedPrefixChanged,
      );
    });

    test('rejects an edited loop instruction already in the prefix', () {
      final oldProgram = compiler.compile([
        Repeat('loop', NumLit(2), [Move('inside', NumLit(1))]),
      ]);
      final machine = AnyamMachine(oldProgram, _NoopTurtle())..step();
      final newProgram = compiler.compile([
        Repeat('loop', NumLit(3), [Move('inside', NumLit(1))]),
      ]);

      final result = analyzer.analyze(
        oldProgram: oldProgram,
        newProgram: newProgram,
        snapshot: machine.snapshot(),
      );

      expect(result.isCompatible, isFalse);
      expect(
        result.reason,
        CheckpointCompatibilityReason.executedPrefixChanged,
      );
    });

    test('rejects a checkpoint missing its active loop frame', () {
      final oldProgram = compiler.compile([
        Repeat('loop', NumLit(2), [Move('inside', NumLit(1))]),
      ]);
      final machine = AnyamMachine(oldProgram, _NoopTurtle())..step();
      final original = machine.snapshot();
      final missingFrame = MachineSnapshot(
        programSignature: original.programSignature,
        programCounter: original.programCounter,
        variables: original.variables,
        loopFrames: const [],
        status: original.status,
        stepsExecuted: original.stepsExecuted,
        trace: original.trace,
        diagnostic: original.diagnostic,
      );

      final result = analyzer.analyze(
        oldProgram: oldProgram,
        newProgram: oldProgram,
        snapshot: missingFrame,
      );

      expect(result.isCompatible, isFalse);
      expect(
        result.reason,
        CheckpointCompatibilityReason.activeLoopStructureChanged,
      );
    });

    test('rejects an active loop frame with no stable target mapping', () {
      final oldProgram = compiler.compile([
        Repeat('loop', NumLit(2), [Move('inside', NumLit(1))]),
      ]);
      final machine = AnyamMachine(oldProgram, _NoopTurtle())..step();
      final original = machine.snapshot();
      final malformed = MachineSnapshot(
        programSignature: original.programSignature,
        programCounter: original.programCounter,
        variables: original.variables,
        loopFrames: [
          LoopFrame(loopStart: 99, remaining: 2, total: 2, blockId: 'loop'),
        ],
        status: original.status,
        stepsExecuted: original.stepsExecuted,
        trace: original.trace,
        diagnostic: original.diagnostic,
      );

      final result = analyzer.analyze(
        oldProgram: oldProgram,
        newProgram: oldProgram,
        snapshot: malformed,
      );

      expect(result.isCompatible, isFalse);
      expect(
        result.reason,
        CheckpointCompatibilityReason.activeLoopStructureChanged,
      );
    });

    test('accepts and rebases loop traces after the PC jumps backward', () {
      final oldProgram = compiler.compile([
        Repeat('old-loop', NumLit(2), [Move('old-move', NumLit(1))]),
      ]);
      final machine = AnyamMachine(oldProgram, _NoopTurtle());
      machine.step(); // loopEnter
      machine.step(); // move
      machine.step(); // loopNext jumps back to the body
      final snapshot = machine.snapshot();
      final newProgram = compiler.compile([
        Repeat('new-loop', NumLit(2), [Move('new-move', NumLit(1))]),
      ]);

      final proof = analyzer.analyze(
        oldProgram: oldProgram,
        newProgram: newProgram,
        snapshot: snapshot,
      );
      final rebased = analyzer.rebaseSnapshot(
        proof: proof,
        oldProgram: oldProgram,
        newProgram: newProgram,
        snapshot: snapshot,
      );

      expect(proof.isCompatible, isTrue);
      expect(rebased, isNotNull);
      expect(rebased!.programCounter, 1);
      expect(rebased.trace.map((event) => event.blockId), [
        'new-loop',
        'new-move',
        'new-loop',
      ]);
      expect(rebased.loopFrames.single.blockId, 'new-loop');
    });

    test('rejects edits anywhere in an active loop body', () {
      final oldProgram = compiler.compile([
        Repeat('loop', NumLit(2), [
          Move('move', NumLit(1)),
          Turn('turn', NumLit(90)),
        ]),
      ]);
      final machine = AnyamMachine(oldProgram, _NoopTurtle())..step();
      final newProgram = compiler.compile([
        Repeat('loop', NumLit(2), [
          Move('move', NumLit(1)),
          Turn('turn', NumLit(180)),
        ]),
      ]);

      final result = analyzer.analyze(
        oldProgram: oldProgram,
        newProgram: newProgram,
        snapshot: machine.snapshot(),
      );

      expect(result.isCompatible, isFalse);
      expect(
        result.reason,
        CheckpointCompatibilityReason.activeLoopStructureChanged,
      );
    });

    test('rejects a snapshot that belongs to another old program', () {
      final oldProgram = compiler.compile([Move('old', NumLit(1))]);
      final otherProgram = compiler.compile([Move('other', NumLit(1))]);
      final snapshot = AnyamMachine(otherProgram, _NoopTurtle()).snapshot();

      final result = analyzer.analyze(
        oldProgram: oldProgram,
        newProgram: oldProgram,
        snapshot: snapshot,
      );

      expect(result.isCompatible, isFalse);
      expect(
        result.reason,
        CheckpointCompatibilityReason.snapshotDoesNotBelongToOldProgram,
      );
    });

    test('rejects custom operation changes in the executed prefix', () {
      final oldProgram = compiler.compile([
        Custom('custom', 'example.old', {'value': NumLit(1)}),
        Move('after', NumLit(2)),
      ]);
      final machine = AnyamMachine(
        oldProgram,
        _NoopTurtle(),
        ops: {'example.old': Op((_, __) {}, const {})},
      )..step();
      final newProgram = compiler.compile([
        Custom('custom', 'example.new', {'value': NumLit(1)}),
        Move('after', NumLit(2)),
      ]);

      final result = analyzer.analyze(
        oldProgram: oldProgram,
        newProgram: newProgram,
        snapshot: machine.snapshot(),
      );

      expect(result.isCompatible, isFalse);
      expect(
        result.reason,
        CheckpointCompatibilityReason.executedPrefixChanged,
      );
    });

    test(
      'accepts unchanged deterministic pure custom operations with a version',
      () {
        final program = compiler.compile([
          Custom('custom', 'example.pure', {'value': NumLit(1)}),
          Move('after', NumLit(2)),
        ]);
        final operation = Op(
          (_, __) {},
          const {},
          semanticVersion: '1.0.0',
          effect: OpEffect.pure,
          deterministic: true,
        );
        final machine = AnyamMachine(
          program,
          _NoopTurtle(),
          ops: {'example.pure': operation},
        )..step();

        final result = analyzer.analyze(
          oldProgram: program,
          newProgram: program,
          snapshot: machine.snapshot(),
          oldOperations: {'example.pure': operation},
          newOperations: {'example.pure': operation},
        );

        expect(result.isCompatible, isTrue);
      },
    );

    test('rejects custom operations without an explicit pure contract', () {
      final program = compiler.compile([
        Custom('custom', 'example.unknown', {'value': NumLit(1)}),
      ]);
      final operation = Op((_, __) {}, const {});
      final machine = AnyamMachine(
        program,
        _NoopTurtle(),
        ops: {'example.unknown': operation},
      )..step();

      final result = analyzer.analyze(
        oldProgram: program,
        newProgram: program,
        snapshot: machine.snapshot(),
        oldOperations: {'example.unknown': operation},
        newOperations: {'example.unknown': operation},
      );

      expect(result.isCompatible, isFalse);
      expect(
        result.reason,
        CheckpointCompatibilityReason.customOperationSemanticsUnknown,
      );
    });

    test('rejects custom operations when semantic versions differ', () {
      final program = compiler.compile([
        Custom('custom', 'example.versioned', {'value': NumLit(1)}),
      ]);
      Op operation(String version) => Op(
        (_, __) {},
        const {},
        semanticVersion: version,
        effect: OpEffect.pure,
        deterministic: true,
      );
      final oldOperation = operation('1.0.0');
      final newOperation = operation('2.0.0');
      final machine = AnyamMachine(
        program,
        _NoopTurtle(),
        ops: {'example.versioned': oldOperation},
      )..step();

      final result = analyzer.analyze(
        oldProgram: program,
        newProgram: program,
        snapshot: machine.snapshot(),
        oldOperations: {'example.versioned': oldOperation},
        newOperations: {'example.versioned': newOperation},
      );

      expect(result.isCompatible, isFalse);
      expect(
        result.reason,
        CheckpointCompatibilityReason.customOperationSemanticsUnknown,
      );
    });

    test(
      'rejects versioned custom operations that declare external effects',
      () {
        final program = compiler.compile([
          Custom('custom', 'example.external', {'value': NumLit(1)}),
        ]);
        final operation = Op(
          (_, __) {},
          const {},
          semanticVersion: '1.0.0',
          effect: OpEffect.external,
          deterministic: true,
        );
        final machine = AnyamMachine(
          program,
          _NoopTurtle(),
          ops: {'example.external': operation},
        )..step();

        final result = analyzer.analyze(
          oldProgram: program,
          newProgram: program,
          snapshot: machine.snapshot(),
          oldOperations: {'example.external': operation},
          newOperations: {'example.external': operation},
        );

        expect(result.isCompatible, isFalse);
        expect(
          result.reason,
          CheckpointCompatibilityReason.customOperationSemanticsUnknown,
        );
      },
    );
  });
}

class _NoopTurtle implements Turtle {
  @override
  void move(num steps) {}

  @override
  void turn(num degrees) {}

  @override
  void say(String text) {}

  @override
  Map<String, Object> get state => const {};
}
