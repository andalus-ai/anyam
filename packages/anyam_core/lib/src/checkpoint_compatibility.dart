import 'dart:convert';

import 'bytecode.dart';

/// Semantic identity for an instruction, excluding source-map metadata.
///
/// Block IDs and source spans are intentionally omitted. Control-flow
/// destinations remain part of the identity so edits that alter a branch or
/// loop boundary are rejected conservatively.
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
  customOperationSemanticsUnknown,
  snapshotNotResumable,
}

/// A proof result tied to the exact program pair and snapshot it analyzed.
///
/// Instances can only be created by [CheckpointCompatibilityAnalyzer], so a
/// caller cannot manufacture a successful proof and use it to rebind a
/// snapshot from another execution.
class CheckpointCompatibility {
  const CheckpointCompatibility._({
    required this.isCompatible,
    required this.reason,
    required this.programCounter,
    required this.loopStartMapping,
    required this._oldProgramSignature,
    required this._newProgramSignature,
    required this._snapshot,
  });

  final bool isCompatible;
  final CheckpointCompatibilityReason reason;

  /// The verified instruction boundary in the new program, when compatible.
  final int? programCounter;

  /// Old-to-new loop-enter PC mapping for active loop frames.
  final Map<int, int> loopStartMapping;

  final String? _oldProgramSignature;
  final String? _newProgramSignature;
  final MachineSnapshot? _snapshot;
}

/// Proves a conservative subset of checkpoint compatibility and can rebind
/// only the exact snapshot/program pair that produced a successful proof.
///
/// The executed prefix must be semantically identical at the same PCs. This
/// rejects insertions, removals, and control-flow changes before the checkpoint
/// rather than attempting heuristic alignment. Custom operations are accepted
/// only when both program revisions resolve the operation to the same explicit,
/// deterministic, pure semantic version. Unknown and side-effecting operations
/// remain incompatible.
class CheckpointCompatibilityAnalyzer {
  const CheckpointCompatibilityAnalyzer();

  CheckpointCompatibility analyze({
    required BytecodeProgram oldProgram,
    required BytecodeProgram newProgram,
    required MachineSnapshot snapshot,
    Map<String, Op> oldOperations = const {},
    Map<String, Op> newOperations = const {},
  }) {
    CheckpointCompatibility incompatible(
      CheckpointCompatibilityReason reason,
    ) => CheckpointCompatibility._(
      isCompatible: false,
      reason: reason,
      programCounter: null,
      loopStartMapping: const {},
      _oldProgramSignature: oldProgram.signature,
      _newProgramSignature: newProgram.signature,
      _snapshot: snapshot,
    );

    bool customOperationCompatible(BytecodeInstruction instruction) {
      final name = instruction.name;
      if (name == null) return false;
      final oldOperation = oldOperations[name];
      final newOperation = newOperations[name];
      if (oldOperation == null ||
          newOperation == null ||
          !oldOperation.checkpointCompatible ||
          !newOperation.checkpointCompatible) {
        return false;
      }
      return oldOperation.semanticVersion == newOperation.semanticVersion &&
          oldOperation.effect == newOperation.effect &&
          oldOperation.deterministic == newOperation.deterministic;
    }

    if (snapshot.programSignature != oldProgram.signature) {
      return incompatible(
        CheckpointCompatibilityReason.snapshotDoesNotBelongToOldProgram,
      );
    }

    if (snapshot.status == MachineStatus.failed) {
      return incompatible(CheckpointCompatibilityReason.snapshotNotResumable);
    }

    final pc = snapshot.programCounter;
    if (pc < 0 ||
        pc > oldProgram.instructions.length ||
        pc > newProgram.instructions.length) {
      return incompatible(CheckpointCompatibilityReason.invalidProgramCounter);
    }

    for (var index = 0; index < pc; index++) {
      final oldInstruction = oldProgram.instructions[index];
      final newInstruction = newProgram.instructions[index];
      if (oldInstruction.semanticFingerprint !=
          newInstruction.semanticFingerprint) {
        return incompatible(
          CheckpointCompatibilityReason.executedPrefixChanged,
        );
      }
      if (oldInstruction.op == BytecodeOp.custom &&
          !customOperationCompatible(oldInstruction)) {
        return incompatible(
          CheckpointCompatibilityReason.customOperationSemanticsUnknown,
        );
      }
    }

    List<int> activeLoopStarts(BytecodeProgram program) {
      if (pc >= program.instructions.length) return const [];
      return [
        for (final span in program.instructions[pc].sourceSpans)
          if (span.start < pc &&
              span.start < program.instructions.length &&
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
      return incompatible(
        CheckpointCompatibilityReason.activeLoopStructureChanged,
      );
    }
    for (var index = 0; index < oldActiveLoops.length; index++) {
      if (oldActiveLoops[index] != newActiveLoops[index] ||
          oldActiveLoops[index] != snapshotActiveLoops[index]) {
        return incompatible(
          CheckpointCompatibilityReason.activeLoopStructureChanged,
        );
      }
    }

    // A loop can move the PC backwards after loopNext. Validate every
    // instruction actually visited, not just the linear prefix before PC.
    for (final event in snapshot.trace) {
      if (event.pc < 0 ||
          event.pc >= oldProgram.instructions.length ||
          event.pc >= newProgram.instructions.length) {
        return incompatible(
          CheckpointCompatibilityReason.invalidProgramCounter,
        );
      }
      final oldInstruction = oldProgram.instructions[event.pc];
      final newInstruction = newProgram.instructions[event.pc];
      if (oldInstruction.op != event.op ||
          oldInstruction.semanticFingerprint !=
              newInstruction.semanticFingerprint) {
        return incompatible(
          CheckpointCompatibilityReason.executedPrefixChanged,
        );
      }
      if (oldInstruction.op == BytecodeOp.custom &&
          !customOperationCompatible(oldInstruction)) {
        return incompatible(
          CheckpointCompatibilityReason.customOperationSemanticsUnknown,
        );
      }
    }

    // While a loop frame is active, edits anywhere in that loop body are
    // rejected—even if the edited instruction has not run in this iteration.
    // This avoids resuming with a loop frame whose future control context has
    // changed since the checkpoint was captured.
    for (final start in snapshotActiveLoops) {
      final oldEnd = oldProgram.instructions[start].jumpTarget;
      final newEnd = newProgram.instructions[start].jumpTarget;
      if (oldEnd == null ||
          newEnd == null ||
          newEnd != oldEnd ||
          oldEnd > oldProgram.instructions.length ||
          newEnd > newProgram.instructions.length) {
        return incompatible(
          CheckpointCompatibilityReason.activeLoopStructureChanged,
        );
      }
      for (var index = start; index < oldEnd; index++) {
        if (oldProgram.instructions[index].semanticFingerprint !=
            newProgram.instructions[index].semanticFingerprint) {
          return incompatible(
            CheckpointCompatibilityReason.activeLoopStructureChanged,
          );
        }
        if (oldProgram.instructions[index].op == BytecodeOp.custom &&
            !customOperationCompatible(oldProgram.instructions[index])) {
          return incompatible(
            CheckpointCompatibilityReason.customOperationSemanticsUnknown,
          );
        }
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
        return incompatible(
          CheckpointCompatibilityReason.activeLoopStructureChanged,
        );
      }
      previousLoopEnd = oldProgram.instructions[start].jumpTarget!;
      loopMapping[start] = start;
    }

    return CheckpointCompatibility._(
      isCompatible: true,
      reason: CheckpointCompatibilityReason.compatible,
      programCounter: pc,
      loopStartMapping: Map.unmodifiable(loopMapping),
      _oldProgramSignature: oldProgram.signature,
      _newProgramSignature: newProgram.signature,
      _snapshot: snapshot,
    );
  }

  /// Creates a snapshot bound to [newProgram] after verifying that [proof]
  /// came from this analyzer's exact [snapshot] and old/new program pair.
  ///
  /// Returns null for an incompatible, stale, or mismatched proof. Trace and
  /// diagnostic source IDs are refreshed from the new program; no instruction
  /// is replayed and no host state is changed.
  MachineSnapshot? rebaseSnapshot({
    required CheckpointCompatibility proof,
    required BytecodeProgram oldProgram,
    required BytecodeProgram newProgram,
    required MachineSnapshot snapshot,
  }) {
    if (!proof.isCompatible ||
        !identical(proof._snapshot, snapshot) ||
        proof._oldProgramSignature != oldProgram.signature ||
        proof._newProgramSignature != newProgram.signature ||
        snapshot.programSignature != oldProgram.signature ||
        proof.programCounter == null) {
      return null;
    }

    final rebasedTrace = <MachineTraceEvent>[];
    for (final event in snapshot.trace) {
      if (event.pc < 0 || event.pc >= newProgram.instructions.length) {
        return null;
      }
      final instruction = newProgram.instructions[event.pc];
      if (instruction.op != event.op) return null;
      rebasedTrace.add(
        MachineTraceEvent(
          step: event.step,
          pc: event.pc,
          blockId: instruction.blockId,
          op: instruction.op,
        ),
      );
    }

    MachineDiagnostic? rebasedDiagnostic;
    final diagnostic = snapshot.diagnostic;
    if (diagnostic != null) {
      final index = diagnostic.instructionIndex;
      if (index < 0 || index >= newProgram.instructions.length) return null;
      final instruction = newProgram.instructions[index];
      if (instruction.op != diagnostic.op) return null;
      rebasedDiagnostic = MachineDiagnostic(
        code: diagnostic.code,
        message: diagnostic.message,
        blockId: instruction.blockId,
        step: diagnostic.step,
        instructionIndex: index,
        op: instruction.op,
      );
    }

    if (snapshot.status == MachineStatus.failed) return null;

    final rebasedFrames = <LoopFrame>[];
    for (final frame in snapshot.loopFrames) {
      final mappedStart = proof.loopStartMapping[frame.loopStart];
      if (mappedStart == null ||
          mappedStart < 0 ||
          mappedStart >= newProgram.instructions.length) {
        return null;
      }
      rebasedFrames.add(
        LoopFrame(
          loopStart: mappedStart,
          remaining: frame.remaining,
          total: frame.total,
          blockId: newProgram.instructions[mappedStart].blockId,
        ),
      );
    }

    return MachineSnapshot(
      programSignature: newProgram.signature,
      programCounter: proof.programCounter!,
      variables: snapshot.variables,
      loopFrames: rebasedFrames,
      status:
          snapshot.status == MachineStatus.completed &&
                  proof.programCounter! < newProgram.instructions.length
              ? MachineStatus.paused
              : snapshot.status,
      stepsExecuted: snapshot.stepsExecuted,
      trace: rebasedTrace,
      diagnostic: rebasedDiagnostic,
    );
  }
}
