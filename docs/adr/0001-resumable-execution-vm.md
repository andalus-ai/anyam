# ADR 0001: Resumable execution with an explicit VM

- Status: Accepted; core VM and interactive editor integration implemented
- Date: 2026-12-26
- Decision owners: Anyam maintainers

## Context

The original core interpreter recursively walked nested `Stmt` lists. Its
`onStep` callback could pause progress at a statement boundary, but the Dart
call stack and loop-local variables were implicit state. They could not be
serialized, inspected, or restored.

Historical output snapshots alone do not restore the next instruction, nested
control flow, or host state. A correct resume point must include all execution
state needed to determine the next observable effect.

## Decision

Introduce a language-neutral, explicit execution virtual machine in
`anyam_core`. Keep the existing recursive `Interpreter` API as a compatibility
path and parity reference.

### Compilation

Compile typed IR into a deterministic, flat instruction sequence. Every
instruction carries its originating `blockId`.

The initial instruction set is:

- `move`, `turn`, `assign`, and `custom` for atomic operations;
- `jumpIfFalse` and `jump` for conditional control flow;
- `loopEnter` and `loopNext` for counted loops.

Compilation resolves branch and loop destinations before execution. No
Flutter types, widgets, painter paths, or editor state enter the bytecode.

### Machine state

The machine owns explicit state:

- program counter (the next instruction to execute);
- numeric variable store;
- loop-frame stack;
- execution status and step count;
- deterministic source trace and structured runtime diagnostic.

A pause occurs between instructions. Resume continues at the saved program
counter; it does not rerun prior instructions. A single-step request executes
at most one instruction and then yields.

### Effects and host boundary

The VM receives the turtle capability and registered extension operations.
Built-in operations are atomic at instruction boundaries. Extension operations
must be deterministic and synchronous for the first VM version; asynchronous
or externally irreversible operations require a later explicit effect protocol.

The core VM does not depend on Flutter, timers, or UI callbacks. Hosts decide
how to schedule calls to `step()`, render trace events, and request
cancellation.

### Snapshots and rewind

A machine snapshot records the VM-owned state, including the program counter
and loop frames. It can only claim to support restoration of external effects
when the host supplies a matching snapshot/restore adapter.

The interactive editor implements such an adapter for its built-in workspace
state. Its checkpoints pair the machine snapshot with turtle position,
heading, drawn lines, spoken output, and turtle state. The editor can navigate
Back/Forward over a bounded 250-checkpoint history without re-executing
instructions.

This does not reverse arbitrary extension side effects. Those effects remain
outside the rewind guarantee until a future reversible-effect protocol is
defined and implemented.

### Compatibility and migration

- Preserve existing IR classes and source block identifiers.
- Preserve the recursive `Interpreter` API while using parity tests to compare
  supported behavior against the VM.
- Use the VM for interactive workspace execution.
- Keep the generated Flutter template's runtime contract separate; migration
  of generated output must be explicit and independently tested.
- Reject unsupported custom operations with a structured diagnostic; never
  silently skip them.

## Consequences

Positive:

- Pause/resume and single-step are explicit state transitions rather than
  suspended recursive call stacks.
- Control flow can be inspected and persisted without relying on Dart stack
  frames.
- The same core VM serves the interactive editor and core tests.
- The editor can restore built-in execution state for bounded Back/Forward
  navigation.

Costs and constraints:

- A bytecode compiler and control-flow validation are additional layers to
  maintain.
- VM/interpreter parity must be tested for nested loops, branches, variables,
  and custom operations.
- True reverse execution for arbitrary extensions requires host-side state
  capture or reversible effects.
- The editor's checkpoint history is intentionally bounded to control memory
  use.

## Acceptance criteria

1. Equivalent IR produces deterministic bytecode with stable source block IDs.
2. Nested `Repeat` and `If` compile to valid jump targets.
3. One call to `step()` executes no more than one instruction.
4. Pausing and resuming does not repeat or skip an instruction.
5. Machine snapshots restore the program counter, variables, and loop frames.
6. Tests prove the VM's observable built-in behavior matches the existing
   interpreter for the supported IR subset.
7. The editor restores the built-in turtle state alongside VM state when
   navigating recorded checkpoints.
