import 'dart:convert';

import 'bytecode.dart';

/// Semantic identity for an instruction, excluding source-map metadata.
///
/// Block IDs and source spans are intentionally omitted: moving or renaming
/// source blocks must not make otherwise identical executable instructions
/// incompatible. Control-flow destinations remain part of the identity so
/// edits that alter a branch or loop boundary are rejected conservatively.
extension BytecodeInstructionSemantics on BytecodeInstruction {
  String get semanticFingerprint => jsonEncode({
        'op': op.name,
        'expression': expression?.toJson(),
        'condition': condition?.toJson(),
        'name': name,
        'add': add,
        'arguments': {
          for (final key in (arguments.keys.toList()..sort()))
            key: arguments[key]!.toJson(),
        },
        'jumpTarget': jumpTarget,
        'loopStart': loopStart,
      });
}

/// Stable reasons explaining why a checkpoint cannot be reused.
enum CheckpointCompatibilityReason {
  compatible,
  snapshotDoesNotBelongToOldProgram,
  invalidProgramCounter,
  executedPrefixChanged,
  activeLoopStructureChanged,
}

/// A pure analysis result. It never mutates either program or the snapshot.
class CheckpointCompatibility {
  const CheckpointCompatibility._({
    required this.isCompatible,
    required this.reason,
    required this.programCounter,
    required this.loopStartMapping,
  });

  factory CheckpointCompatibility.compatible({
    required int programCounter,
    required Map<int, int> loopStartMapping,
  }) =>
      CheckpointCompatibility._(
        isCompatible: true,
        reason: CheckpointCompatibilityReason.compatible,
        programCounter: programCounter,
        loopStartMapping: Map.unmodifiable(loopStartMapping),
      );

  factory CheckpointCompatibility.incompatible(
    CheckpointCompatibilityReason reason,
  ) =>
      CheckpointCompatibility._(
        isCompatible: false,
        reason: reason,
        programCounter: null,
        loopStartMapping: const {},
      );

  final bool isCompatible;
  final CheckpointCompatibilityReason reason;

  /// The unchanged instruction boundary in the new program, when compatible.
  final int? programCounter;

  /// Old-to-new loop-enter PC mapping for active loop frames.
  final Map<int, int> loopStartMapping;
}

/// Proves only the conservative subset needed for safe checkpoint reuse.
///
/// The executed instruction prefix must be semantically identical at the same
/// PCs. This deliberately rejects insertions, removals, and control-flow
/// changes before the checkpoint rather than attempting heuristic alignment.
/// Snapshot rebasing and host-effect compatibility are separate concerns.
class CheckpointCompatibilityAnalyzer {
  const CheckpointCompatibilityAnalyzer();

  CheckpointCompatibility analyze({
    required BytecodeProgram oldProgram,
    required BytecodeProgram newProgram,
    required MachineSnapshot snapshot,
  }) {
    if (snapshot.programSignature != oldProgram.signature) {
      return CheckpointCompatibility.incompatible(
        CheckpointCompatibilityReason.snapshotDoesNotBelongToOldProgram,
      );
    }

    final pc = snapshot.programCounter;
    if (pc < 0 || pc > oldProgram.instructions.length ||
        pc > newProgram.instructions.length) {
      return CheckpointCompatibility.incompatible(
        CheckpointCompatibilityReason.invalidProgramCounter,
      );
    }

    for (var index = 0; index < pc; index++) {
      if (oldProgram.instructions[index].semanticFingerprint !=
          newProgram.instructions[index].semanticFingerprint) {
        return CheckpointCompatibility.incompatible(
          CheckpointCompatibilityReason.executedPrefixChanged,
        );
      }
    }

    List<int> activeLoopStarts(BytecodeProgram program) {
      if (pc >= program.instructions.length) return const [];
      return [
        for (final span in program.instructions[pc].sourceSpans)
          if (span.start < pc && span.start < program.instructions.length &&
              program.instructions[span.start].op == BytecodeOp.loopEnter)
            span.start,
      ];
    }

    final oldActiveLoops = activeLoopStarts(oldProgram);
    final newActiveLoops = activeLoopStarts(newProgram);
    final snapshotActiveLoops =
        snapshot.loopFrames.map((frame) => frame.loopStart).toList();
    if (oldActiveLoops.length != newActiveLoops.length ||
        oldActiveLoops.length != snapshotActiveLoops.length) {
      return CheckpointCompatibility.incompatible(
        CheckpointCompatibilityReason.activeLoopStructureChanged,
      );
    }
    for (var index = 0; index < oldActiveLoops.length; index++) {
      if (oldActiveLoops[index] != newActiveLoops[index] ||
          oldActiveLoops[index] != snapshotActiveLoops[index]) {
        return CheckpointCompatibility.incompatible(
          CheckpointCompatibilityReason.activeLoopStructureChanged,
        );
      }
    }

    final loopMapping = <int, int>{};
    final seenLoops = <int>{};
    var previousLoopEnd = oldProgram.instructions.length;
    for (final frame in snapshot.loopFrames) {
      final start = frame.loopStart;
      if (!seenLoops.add(start) ||
          start < 0 ||
          start >= pc ||
          frame.total <= 0 ||
          frame.remaining <= 0 ||
          frame.remaining > frame.total ||
          start >= oldProgram.instructions.length ||
          start >= newProgram.instructions.length ||
          oldProgram.instructions[start].op != BytecodeOp.loopEnter ||
          newProgram.instructions[start].op != BytecodeOp.loopEnter ||
          oldProgram.instructions[start].semanticFingerprint !=
              newProgram.instructions[start].semanticFingerprint ||
          oldProgram.instructions[start].jumpTarget! > previousLoopEnd) {
        return CheckpointCompatibility.incompatible(
          CheckpointCompatibilityReason.activeLoopStructureChanged,
        );
      }
      previousLoopEnd = oldProgram.instructions[start].jumpTarget!;
      loopMapping[start] = start;
    }

    return CheckpointCompatibility.compatible(
      programCounter: pc,
      loopStartMapping: loopMapping,
    );
  }
}
