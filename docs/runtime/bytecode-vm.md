# Core bytecode VM

The core bytecode VM is the first implementation slice of the resumable-execution
architecture in [ADR 0001](../adr/0001-resumable-execution-vm.md).

## Current scope

`BytecodeCompiler` lowers the current typed statement IR into a flat,
deterministic instruction stream. Every instruction retains its source
`blockId`. The initial instruction set covers:

- Move, turn, variable assignment/change, and registered custom operations.
- Conditional branches using explicit conditional and unconditional jumps.
- Counted loops using explicit loop-enter/loop-next instructions.

`AnyamMachine.step()` executes no more than one instruction and yields in
`paused` state. Calling `resume()` marks the machine ready to continue;
subsequent `step()` or `run()` calls continue from the stored program counter.
The machine owns its variable store, loop-frame stack, trace, step count,
status, and structured runtime diagnostic.

## Snapshot contract

`MachineSnapshot` captures the VM-owned state needed to continue at an
instruction boundary: bytecode identity, program counter, variables, loop
frames, status, step count, trace, and diagnostic. Restoring a snapshot against
a different bytecode program is rejected.

Snapshots do **not** undo effects already applied to a turtle or extension.
A host must provide a matching snapshot/restore mechanism before the product
can claim reversible execution or true reverse stepping.

## Compatibility

The existing recursive `Interpreter` remains available. This VM is additive;
the Flutter runtime and generated Flutter templates are not migrated in this
slice. The VM should only replace those paths after parity tests cover the
supported IR and extension operation contract.

## Example

```dart
final bytecode = BytecodeCompiler().compile(program.body);
final machine = AnyamMachine(bytecode, turtle);

// Execute one instruction and yield.
machine.step();

// Capture complete VM-owned state at this boundary.
final checkpoint = machine.snapshot();

// Continue later without replaying previous bytecode instructions.
machine.resume();
machine.run();

// Restore VM state (host effects are not rolled back).
machine.restore(checkpoint);
```

## Known boundaries

- The initial VM supports the currently defined `Move`, `Turn`, `Assign`,
  `If`, `Repeat`, and `Custom` statement nodes.
- Extension operations are synchronous and atomic from the VM's perspective.
- The current `run()` helper runs synchronously to completion or failure.
  Hosts that need frame scheduling should drive the machine with repeated
  `step()` calls.
- A VM instruction, not necessarily a source block, is the unit of stepping.
  Compound control-flow blocks can therefore emit more than one instruction.
