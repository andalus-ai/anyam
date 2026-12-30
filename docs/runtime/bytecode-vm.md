# Core bytecode VM

The core bytecode VM implements the resumable-execution architecture in
[ADR 0001](../adr/0001-resumable-execution-vm.md). It is used by the interactive
editor runtime; the recursive interpreter remains available for compatibility
and parity testing.

## Compilation and instruction set

`BytecodeCompiler` lowers typed statement IR into a flat, deterministic
instruction stream. Every instruction retains its source `blockId` and an
ordered path of enclosing source spans. A span is a half-open bytecode range
(`[start, endExclusive)`) for one source statement, so structured statements
include their generated branches, loop controls, and nested bodies. The span
metadata participates in the program signature. The instruction set covers:

- Move, turn, variable assignment/change, and registered custom operations.
- Conditional branches using explicit conditional and unconditional jumps.
- Counted loops using explicit loop-enter/loop-next instructions.

The compiler resolves control-flow destinations and validates the resulting
program before execution. Unsupported expression or comparison operators and
malformed jump/loop structures are rejected before the machine runs.

## Machine execution

`AnyamMachine` owns the program counter, numeric variable store, loop-frame
stack, trace, step count, status, and structured diagnostic. Its derived
`executionFrames` view maps the next instruction back to nested source spans
and enriches active repeat blocks with the current iteration and total.

- `step()` executes at most one bytecode instruction and yields in
  `MachineStatus.paused`.
- `resume()` marks a paused machine ready to continue at its current program
  counter.
- `run()` is a synchronous convenience for non-UI hosts.
- The default instruction limit is 5,000 and can be configured by the host.
- A bytecode instruction is the unit of `step()`. The editor's Step Into
  executes one instruction. Step Over uses the innermost source span at the
  current program counter and continues until execution leaves that span.
  This means a conditional or counted loop is stepped as one source statement,
  including nested body instructions and repeated loop iterations.

## Interactive editor host

The editor's `Workspace` is the host for interactive runs. It compiles the
workspace to typed IR, creates an `AnyamMachine`, and drives one instruction at
a time. It yields between instructions so the UI can repaint, show the active
source block, process stop requests, and update inspectors.

The workspace records an initial checkpoint and a checkpoint after each
instruction boundary. Each checkpoint contains:

- The VM's `MachineSnapshot`.
- Turtle position and heading.
- The drawn line segments and spoken output.
- The turtle state map used by built-in operations.

The editor exposes Back/Forward navigation over a bounded history of at most
250 checkpoints, plus pause, resume, Step Into, and source-span-aware Step Over.
The execution inspector also shows the active nested source stack, repeat
iteration progress, and the current numeric variable store. These frames are
source-context frames, not function-call frames: the current language has no
user-defined function calls.
Variable watches can be added by identifier in the inspector. The selected
watch list belongs to the workspace, while each displayed value is read from
the currently restored VM checkpoint. Selecting an earlier trace event or
stepping Back/Forward therefore updates watched values (including showing
`<not set>` before a variable is initialized) without changing the watch list
or re-executing instructions. A selected history boundary also exposes the
variable mutations made by its incoming instruction, including each variable's
previous and new value. Boundaries without variable mutations show no delta.
Watch expressions remain intentionally limited to variable names.
Restoring a checkpoint restores VM and captured workspace state without
re-executing the program. Starting a new run clears the previous
execution history. Click event handlers execute as a new VM run initialized
with the current variable values.

## Snapshot and side-effect contract

`MachineSnapshot` captures the VM-owned state needed to continue at an
instruction boundary: bytecode identity, program counter, variables, loop
frames, status, step count, trace, and diagnostic. Restoring a snapshot against
a different bytecode program is rejected.

The editor checkpoint additionally restores the built-in turtle state listed
above. This does not make arbitrary extension side effects reversible. An
extension that writes to a file, network service, global singleton, or another
external system is outside the workspace checkpoint unless it supplies a
future explicit reversible-effect contract. Do not advertise those effects as
undoable.

## Compatibility

The recursive `Interpreter` remains available as a compatibility API and
reference implementation. The interactive workspace execution path uses the
bytecode VM. The generated Flutter code template is a separate target/runtime
and should not be assumed to use the editor's `AnyamMachine` unless its
generated output explicitly includes that runtime.

## Core usage

```dart
final bytecode = BytecodeCompiler().compile(program.body);
final machine = AnyamMachine(bytecode, turtle);

// Execute one instruction and yield.
machine.step();

// Capture VM-owned state at this boundary.
final checkpoint = machine.snapshot();

// Continue later without replaying previous bytecode instructions.
machine.resume();
machine.run();

// Restore VM state. Host effects require their own adapter.
machine.restore(checkpoint);
```

## Known boundaries

- The initial VM supports the currently defined `Move`, `Turn`, `Assign`,
  `If`, `Repeat`, and `Custom` statement nodes.
- Extension operations are synchronous and atomic from the VM's perspective.
- The core VM does not schedule itself; hosts decide how to drive `step()`.
- The editor's 250-entry history is a bounded inspection/rewind window, not an
  unlimited event log.
- External extension effects are not automatically captured or reversed.


### Conditional variable breakpoints

The editor can pause live execution when a numeric variable changes to a value
that satisfies a conditional breakpoint. Enter a comparison such as
`count >= 10`, `score == 100`, or `remaining != 0` in the debugger's
Conditional breakpoints section. Supported operators are `==`, `!=`, `<`,
`<=`, `>`, and `>=`; targets may be integer or decimal values, including
negative values.

Conditions are parsed as a variable identifier, comparison operator, and
numeric literal. They do not evaluate arbitrary expressions or code. A
breakpoint is checked only when its variable changes, so an unchanged value
does not repeatedly pause execution. Breakpoints remain configured while
moving through the current workspace's execution history and can be removed
from the inspector.


### Source block breakpoints

A source breakpoint is attached to a visual block by selecting its circular
marker on the canvas. Execution pauses **before** the VM executes the first
instruction for that block. The marker is shown in the canvas and the
Execution Inspector lists all configured source breakpoints.

Breakpoints can be disabled temporarily or removed from the inspector. A
disabled breakpoint remains configured and can be re-enabled. When execution
resumes from a breakpoint, the paused instruction is allowed to run once rather
than immediately triggering the same breakpoint again. A later loop iteration
that returns to the block can trigger it again.
