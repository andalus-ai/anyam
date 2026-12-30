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
      expect(result.reason,
          CheckpointCompatibilityReason.executedPrefixChanged);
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
      expect(result.reason,
          CheckpointCompatibilityReason.executedPrefixChanged);
    });

    test('rejects changed branch destinations before a checkpoint', () {
      final oldProgram = compiler.compile([
        If('if', Compare(NumLit(1), '<', NumLit(2)), [
          Move('then', NumLit(1)),
        ], [
          Turn('else', NumLit(90)),
        ]),
        Move('after', NumLit(2)),
      ]);
      final machine = AnyamMachine(oldProgram, _NoopTurtle())..step();
      final newProgram = compiler.compile([
        If('if', Compare(NumLit(1), '<', NumLit(2)), [
          Move('then', NumLit(1)),
          Move('extra', NumLit(3)),
        ], [
          Turn('else', NumLit(90)),
        ]),
        Move('after', NumLit(2)),
      ]);

      final result = analyzer.analyze(
        oldProgram: oldProgram,
        newProgram: newProgram,
        snapshot: machine.snapshot(),
      );

      expect(result.isCompatible, isFalse);
      expect(result.reason,
          CheckpointCompatibilityReason.executedPrefixChanged);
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
      expect(result.reason,
          CheckpointCompatibilityReason.executedPrefixChanged);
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
      expect(result.reason,
          CheckpointCompatibilityReason.activeLoopStructureChanged);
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
          LoopFrame(
            loopStart: 99,
            remaining: 2,
            total: 2,
            blockId: 'loop',
          ),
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
      expect(result.reason,
          CheckpointCompatibilityReason.activeLoopStructureChanged);
    });

    test('rebases a proven snapshot and refreshes trace source IDs', () {
      final oldProgram = compiler.compile([
        Move('old-move', NumLit(4)),
        Turn('old-turn', NumLit(90)),
      ]);
      final machine = AnyamMachine(oldProgram, _NoopTurtle())..step();
      final snapshot = machine.snapshot();
      final newProgram = compiler.compile([
        Move('new-move', NumLit(4)),
        Turn('new-turn', NumLit(90)),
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

      expect(rebased, isNotNull);
      expect(rebased!.programSignature, newProgram.signature);
      expect(rebased.programCounter, 1);
      expect(rebased.trace.single.blockId, 'new-move');
      final resumed = AnyamMachine(newProgram, _NoopTurtle())
        ..restore(rebased);
      expect(resumed.programCounter, 1);
      expect(resumed.trace.single.blockId, 'new-move');
    });

    test('cannot apply a proof to a different snapshot instance', () {
      final oldProgram = compiler.compile([Move('move', NumLit(4))]);
      final newProgram = compiler.compile([Move('renamed', NumLit(4))]);
      final first = AnyamMachine(oldProgram, _NoopTurtle())..step();
      final second = AnyamMachine(oldProgram, _NoopTurtle())..step();
      final proof = analyzer.analyze(
        oldProgram: oldProgram,
        newProgram: newProgram,
        snapshot: first.snapshot(),
      );

      expect(
        analyzer.rebaseSnapshot(
          proof: proof,
          oldProgram: oldProgram,
          newProgram: newProgram,
          snapshot: second.snapshot(),
        ),
        isNull,
      );
    });

    test('rejects rebasing when executed custom effects are unversioned', () {
      final program = compiler.compile([
        Custom('custom', 'example.effect', {'value': NumLit(1)}),
      ]);
      final machine = AnyamMachine(
        program,
        _NoopTurtle(),
        ops: {'example.effect': Op((_, __) {}, const {})},
      )..step();

      final proof = analyzer.analyze(
        oldProgram: program,
        newProgram: program,
        snapshot: machine.snapshot(),
      );

      expect(proof.isCompatible, isFalse);
      expect(proof.reason,
          CheckpointCompatibilityReason.customOperationSemanticsUnknown);
    });

    test('rejects a snapshot that belongs to another old program', () {
      final oldProgram = compiler.compile([Move('old', NumLit(1))]);
      final otherProgram = compiler.compile([Move('other', NumLit(1))]);
      final snapshot =
          AnyamMachine(otherProgram, _NoopTurtle()).snapshot();

      final result = analyzer.analyze(
        oldProgram: oldProgram,
        newProgram: oldProgram,
        snapshot: snapshot,
      );

      expect(result.isCompatible, isFalse);
      expect(result.reason,
          CheckpointCompatibilityReason.snapshotDoesNotBelongToOldProgram);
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
      expect(result.reason,
          CheckpointCompatibilityReason.executedPrefixChanged);
    });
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
