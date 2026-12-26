# ADR 0001: Resumable execution with an explicit VM

- Status: Accepted for implementation
- Date: 2026-12-26
- Decision owners: Anyam maintainers

## Context

The current core interpreter recursively walks nested `Stmt` lists. Its `onStep` callback can pause progress at a statement boundary, but the Dart call stack and loop-local variables are implicit state. They cannot be serialized, inspected, or restored. The generated Flutter runtime has a separate controller and can inspect captured output snapshots, but those snapshots do not restore the next instruction, nested control flow, or host state.

We must not describe historical snapshot browsing as resumable time travel. A correct resume point must include all execution state needed to determine the next observable effect.

## Decision

Introduce a language-neutral, explicit execution virtual machine in `anyam_core`. Keep the existing recursive `Interpreter` API as a compatibility facade until the VM has parity and consumers migrate.

### Compilation

Compile the existing typed IR into a deterministic, flat instruction sequence. Every instruction carries its originating `blockId`.

The initial instruction set is:

- `move`, `turn`, `assign`, and `custom` for atomic operations;
- `jumpIfFalse` and `jump` for conditional control flow;
- `loopEnter` and `loopNext` for counted loops.

Compilation resolves branch and loop destinations before execution. No Flutter types, widgets, painter paths, or editor state may enter the bytecode.

### Machine state

The machine owns explicit state:

- program counter (the next instruction to execute);
- numeric variable store;
- loop-frame stack (loop instruction, remaining/total iterations, and exit destination);
- execution status and step count;
- current source block and structured diagnostic;
- deterministic trace/event sequence.

A pause occurs between instructions. Resume continues at the saved program counter; it does not rerun prior instructions. A single-step request executes at most one instruction and then yields.

### Effects and host boundary

The VM receives a narrow host/effect interface for turtle operations and extension operations. Built-in operations are atomic at instruction boundaries. Extension operations must be deterministic and synchronous for the first VM version; asynchronous or externally irreversible operations require a later explicit effect protocol.

The core VM must not depend on Flutter, timers, or UI callbacks. Hosts decide how to schedule calls to `step()`, render trace events, and request cancellation.

### Snapshots and rewind

A machine snapshot records the complete VM state, including the program counter and loop frames. It may only claim to support restoration of external effects when the host supplies a matching snapshot/restore adapter. Without that adapter, snapshots support VM-state inspection and forward resume only; they do not promise that already-issued turtle or extension effects can be undone.

The first implementation slice will establish bytecode compilation and deterministic forward stepping/resume. Host-state restoration and backward execution are a separate follow-up.

### Compatibility and migration

- Preserve existing IR classes and source block identifiers.
- Preserve the existing `Interpreter.run(List<Stmt>)` behavior while adding parity tests against the VM.
- Keep existing Flutter execution controls working until the generated runtime is migrated.
- Do not remove the current trace/snapshot inspection UI as part of the VM introduction.
- Reject unsupported custom operations with a structured diagnostic; never silently skip them.

## Consequences

Positive:
- Pause/resume and single-step become explicit state transitions rather than suspended recursive call stacks.
- Control flow can be inspected and persisted without relying on Dart stack frames.
- The same VM can serve the app interpreter, tests, and future debugging tools.

Costs and constraints:
- A bytecode compiler and control-flow validation are additional layers to maintain.
- VM/interpreter parity must be tested for nested loops, branches, variables, and custom operations.
- True reverse execution requires host-side state capture or reversible effects; VM snapshots alone are insufficient.

## Acceptance criteria

1. Equivalent IR produces deterministic bytecode with stable source block IDs.
2. Nested `Repeat` and `If` compile to valid jump targets.
3. One call to `step()` executes no more than one instruction.
4. Pausing and resuming does not repeat or skip an instruction.
5. Machine snapshots restore the program counter, variables, and loop frames.
6. Tests prove the VM's observable built-in behavior matches the existing interpreter for the supported IR subset.
