# Migrating from Interpreter to AnyamMachine

## Status

AnyamMachine is the canonical execution engine. The older Interpreter is
deprecated but remains exported so existing integrations can migrate without
an immediate breaking release. No new runtime features should be added to the
legacy executor.

## Migration

The legacy API accepts structured IR and an asynchronous per-block callback:

~~~dart
final interpreter = Interpreter(
  turtle,
  (blockId) async => highlightAndContinue(blockId),
  registry.ops,
);
await interpreter.run(ir.start);
~~~

The VM API compiles the same IR to validated bytecode and executes at
instruction boundaries:

~~~dart
final bytecode = BytecodeCompiler().compile(ir.start);
final machine = AnyamMachine(
  bytecode,
  turtle,
  ops: registry.ops,
  onTrace: (event) => highlightBlock(event.blockId),
);

while (machine.status != MachineStatus.completed &&
    machine.status != MachineStatus.failed) {
  machine.step();
}
~~~

## API mapping

| Legacy Interpreter | AnyamMachine |
| --- | --- |
| run(ir.start) | BytecodeCompiler().compile(ir.start), then run() or repeated step() |
| onStep(blockId) | onTrace(MachineTraceEvent) |
| variables | variables |
| trace / RuntimeTraceEvent | trace / MachineTraceEvent |
| diagnostic / RuntimeDiagnostic | diagnostic / MachineDiagnostic |
| fixed maxSteps | configurable AnyamMachine(maxSteps: ...) |
| no VM snapshot | snapshot() / restore(snapshot) |

The VM step() executes at most one bytecode instruction and yields in
MachineStatus.paused. Call resume() before continuing if the host uses status
transitions directly. run() continues synchronously until a terminal state.

## Behavioral notes

- VM trace events are instruction-level, not a one-for-one replacement for
  legacy source-block visits. Use executionFrames when the UI needs the nested
  source context at the next instruction boundary.
- A bytecode snapshot restores VM-owned state only. It does not reverse
  mutations already made to the turtle or other extension-provided host
  capabilities.
- The VM validates bytecode control-flow and expression invariants before
  execution. Runtime failures are exposed through MachineDiagnostic.
- Keep extension operation registrations shared between both paths during the
  migration window; both engines accept the registry's operation map.

## Removal policy

Do not remove Interpreter in a minor release. Removal requires a breaking
release, a migration period, and confirmation that downstream integrations
have moved to AnyamMachine.
