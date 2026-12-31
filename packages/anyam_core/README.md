# anyam_core

The language and runtime foundation for Anyam. This package owns the block
model, semantic registry, typed intermediate representation (IR), compiler
from workspace blocks to IR, bytecode compiler, and execution engines.

## Execution

New execution paths should use the bytecode virtual machine:

~~~dart
final ir = registry.compile(workspaceBlocks);
final bytecode = BytecodeCompiler().compile(ir.start);
final machine = AnyamMachine(bytecode, turtle, ops: registry.ops);

while (machine.status != MachineStatus.completed &&
    machine.status != MachineStatus.failed) {
  machine.step();
}
~~~

AnyamMachine is the canonical runtime. It supports one-instruction stepping,
pause/resume, source-mapped trace events, and snapshots of VM-owned state.
Snapshots do not rewind external turtle or extension side effects; a host
adapter is required for that.

The older structured-IR Interpreter remains exported for compatibility but
is deprecated. It receives no new runtime features. See the migration guide
at ../../docs/runtime/interpreter-migration.md.

## Package boundaries

- language.dart: blocks, semantic definitions, extension registration, and
  workspace-to-IR lowering.
- ir.dart: typed language IR.
- bytecode.dart: validated bytecode, source spans, compiler, and VM.
- interpreter.dart: deprecated legacy IR executor and compatibility diagnostics.
- extension.dart: atomic construction of extension registries.
