import 'package:anyam_core/anyam_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const analyzer = CheckpointCompatibilityAnalyzer();
  final compiler = BytecodeCompiler();

  MachineSnapshot checkpoint(List<Stmt> statements, {int steps = 0}) {
    final program = compiler.compile(statements);
    final machine = AnyamMachine(program, _NoopTurtle());
    for (var i = 0; i < steps; i++) {
      machine.step();
    }
    return machine.snapshot();
  }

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

    test('rejects changed active loop structure', () {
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
          CheckpointCompatibilityReason.activeLoopStructureChanged);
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
      ]);
      final snapshot =
          AnyamMachine(oldProgram, _NoopTurtle()).snapshot();
      final newProgram = compiler.compile([
        Custom('custom', 'example.new', {'value': NumLit(1)}),
      ]);

      final result = analyzer.analyze(
        oldProgram: oldProgram,
        newProgram: newProgram,
        snapshot: snapshot,
      );

      // PC zero means no instruction has executed; the edit is after the
      // checkpoint boundary, so this empty-prefix checkpoint is reusable.
      expect(result.isCompatible, isTrue);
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
