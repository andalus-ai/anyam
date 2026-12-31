# ADR 0002: Source-aware checkpoint compatibility after edits

- Status: Accepted
- Date: 2026-12-30
- Decision owners: Anyam maintainers

## Context

The editor currently invalidates all execution history when its block program
changes. This is deliberately conservative: a VM snapshot contains a program
counter and loop-frame indices that refer to one exact compiled bytecode
program. Reusing those values against newly compiled bytecode merely because
some source block IDs still match can resume at the wrong instruction or with
incorrect control-flow state.

The bytecode compiler already emits source spans and deterministic program
signatures. The VM snapshot records the program signature, program counter,
variables, loop frames, status, step count, trace, and diagnostic. Workspace
checkpoints additionally capture built-in turtle state. These are useful
foundations, but they do not yet define a safe mapping between revisions.

## Decision

Keep full invalidation as the default until an explicit compatibility check
proves that a checkpoint can be mapped to the new program. Compatibility is a
proof obligation, not a best-effort guess.

A future implementation may preserve a checkpoint only when all of the
following hold:

1. **Same execution semantics.** The new program's executed instruction
   prefix is semantically identical to the old program's prefix up to the
   checkpoint boundary. Comparison includes operation, operands, assignment
   target and mode, custom operation identity/arguments, and relevant
   control-flow destinations. Source IDs alone are insufficient.
2. **Stable program counter mapping.** The old next-instruction boundary maps
   unambiguously to a boundary in the new instruction stream. Mapping by raw
   integer PC is not sufficient after insertions or deletions.
3. **Equivalent active control context.** Every active branch/loop context is
   structurally equivalent. Active loop frames must map to the same loop
   semantics and iteration state; matching loop block IDs without matching
   loop structure is insufficient.
4. **Preserved data dependencies.** All values in the snapshot remain valid
   because every instruction that could have produced or changed them before
   the boundary is unchanged. The implementation must not infer this from
   visual proximity or source order alone.
5. **Compatible host state.** The workspace host snapshot must correspond to
   the same observable effects as the VM snapshot. A checkpoint cannot be
   retained if an edit invalidates, duplicates, or changes the meaning of
   effects already applied to the host.
6. **Compatible extension semantics.** Custom operations encountered in the
   preserved prefix must resolve in both program revisions to the same
   registered semantic version and explicitly declare deterministic, pure
   effects. Missing metadata, changed versions, workspace-state mutations,
   and external effects make the checkpoint incompatible.

If any condition cannot be established, discard the checkpoint and require a
fresh run. Never silently coerce loop frames, rewrite a PC heuristically, or
replay instructions with potentially irreversible effects.

## Conservative first implementation

The first implementation should support only checkpoints whose executed
prefix and active control-flow dependencies can be proven identical. It may
reject edits that are intuitively harmless, including edits later in an active
loop body, if those edits alter a branch destination, loop boundary, or
instruction mapping.

The implementation should be layered:

1. Add immutable instruction identity/fingerprints that exclude incidental
   source-span offsets but include execution semantics.
2. Add a compatibility result type that reports a stable reason code and the
   old/new boundary mapping; do not mutate snapshots during analysis.
3. Validate active loop frames and enclosing control-flow structure explicitly.
4. Add a separate snapshot-rebase operation that can only be called with a
   successful compatibility result and produces a snapshot bound to the new
   program signature.
5. Integrate the proof into workspace edit/recompile flow. Keep full
   invalidation whenever compilation fails or compatibility is unknown.
6. Give custom operations an explicit effect class, deterministic declaration,
   and semantic version. Only deterministic pure operations with matching
   versions may participate in checkpoint proofs. Workspace-state and external
   effects remain rejected until a snapshot-participant contract exists.

A compatibility result must be deterministic and side-effect free. It should
be testable in `anyam_core` without Flutter or editor dependencies.

## Required test matrix

- Edit a statement strictly after a completed, top-level checkpoint: preserve
  only if the executed prefix and boundary mapping are unchanged.
- Edit an already executed assignment expression: reject.
- Insert, remove, or reorder a statement before the checkpoint: reject unless
  an explicit unambiguous semantic mapping is proven.
- Edit a branch whose control-flow destination is referenced by the checkpoint
  prefix: reject.
- Edit an inactive branch: preserve only if branch structure and all referenced
  destinations remain compatible.
- Edit a loop count before or during the loop: reject.
- Edit a loop body while a loop frame is active: reject in the first version.
- Edit a statement after a completed loop: preserve only if loop frame state
  is empty and the prefix mapping remains exact.
- Nested loops and conditionals: reject any ambiguous frame or target mapping.
- Change/remove a custom operation implementation or its declared effect
  contract: reject.
- Custom operation with no effect/version metadata: reject.
- Deterministic pure custom operation with an identical semantic version:
  accept when its instruction and arguments are unchanged.
- Custom operation with a changed semantic version, workspace-state effect, or
  external effect: reject.
- Change only editor presentation metadata: preserve if it is not part of IR
  or bytecode semantics.
- Failed compilation: retain no stale execution history.

## Consequences

Positive:

- The editor can eventually preserve useful history for provably safe edits.
- Compatibility logic lives in the platform-neutral core and can be exhaustively
  tested.
- Conservative rejection protects users from silently corrupted VM or host
  state.

Costs and constraints:

- Some safe edits will initially force a rerun.
- Stable source IDs and source spans remain useful for diagnostics, but cannot
  replace semantic instruction and control-flow comparison.
- Extension authors are responsible for bumping semantic versions whenever
  runtime meaning changes; incorrect declarations can invalidate the safety
  guarantee.
- Workspace-state and external effects remain incompatible until a future
  snapshot-participant API can capture and restore them.
- The first implementation is intentionally narrower than general live-edit
  debugging.

## Acceptance criteria

1. Compatibility analysis is deterministic, pure, and independent of Flutter.
2. It produces an explicit compatible/incompatible result with reason codes.
3. A compatible result includes a verified new instruction boundary and
   validated active loop-frame mapping.
4. Snapshot rebasing rejects results from another program pair or boundary.
5. Tests cover the required edit matrix, including nested loops, branches,
   and extension operations.
6. Workspace history remains fully invalidated whenever proof fails or is
   unavailable.
