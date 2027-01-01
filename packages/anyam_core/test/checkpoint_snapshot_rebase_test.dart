import 'package:anyam_core/anyam_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const analyzer = CheckpointCompatibilityAnalyzer();
  final compiler = BytecodeCompiler();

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
    final resumed = AnyamMachine(newProgram, _NoopTurtle())..restore(rebased);
    expect(resumed.programCounter, 1);
    expect(resumed.trace.single.blockId, 'new-move');
  });

  test(
    'turns a completed checkpoint into a resumable boundary when code is appended',
    () {
      final oldProgram = compiler.compile([Move('move', NumLit(4))]);
      final machine = AnyamMachine(oldProgram, _NoopTurtle())..run();
      final snapshot = machine.snapshot();
      final newProgram = compiler.compile([
        Move('move', NumLit(4)),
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
      expect(rebased!.status, MachineStatus.paused);
      final resumed = AnyamMachine(newProgram, _NoopTurtle())..restore(rebased);
      expect(resumed.step(), MachineStatus.completed);
      expect(resumed.trace.last.blockId, 'new-turn');
    },
  );

  test('reports failed VM snapshots as non-resumable', () {
    final program = compiler.compile([Move('move', NumLit(4))]);
    final machine = AnyamMachine(program, _NoopTurtle(), maxSteps: 0)..step();

    final proof = analyzer.analyze(
      oldProgram: program,
      newProgram: program,
      snapshot: machine.snapshot(),
    );

    expect(proof.isCompatible, isFalse);
    expect(proof.reason, CheckpointCompatibilityReason.snapshotNotResumable);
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
    expect(
      proof.reason,
      CheckpointCompatibilityReason.customOperationSemanticsUnknown,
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
