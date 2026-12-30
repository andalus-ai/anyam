# Anyam architecture

## 1. Purpose

Anyam is a visual programming environment. Users assemble blocks in a workspace; the language layer translates those blocks into executable semantics; programs can then run in the interpreter or be emitted as source for supported targets.

The central architectural rule is:

> The language meaning of a program must not depend on how the editor draws or arranges its blocks.

This keeps the editor replaceable, makes extensions composable, and allows execution and code generation to share the same language model.

## 2. Repository map

| Area | Current responsibility |
| --- | --- |
| `packages/anyam_core` | Block definitions/registry, language-facing models, lowering, typed IR, recursive interpreter, bytecode compiler, and VM |
| `packages/anyam_editor` | Workspace editing, VM host adapter, execution scheduling, and reversible built-in workspace history |
| `packages/anyam_design_system` | Block presentation and shape painting |
| `packages/anyam_codegen` | IR-to-target code generation |
| `packages/anyam_lessons` | Lesson/challenge content |
| `extensions/*` | Additional block families and runtime/codegen operations |
| `apps/anyam_app` | Flutter application composition and extension registration |

The table describes current package placement, not a requirement that all future functionality remain in these exact files.

## 3. Current program flow

1. The app constructs a block registry by registering the built-in extensions.
2. The workspace stores and edits block instances, including their connections and field values.
3. The registry compiler lowers eligible blocks into typed IR.
4. For interactive workspace execution, `BytecodeCompiler` lowers the IR into deterministic bytecode and `AnyamMachine` executes it.
5. The editor drives one VM instruction at a time, publishes source-block activity, and records bounded checkpoints for the VM and built-in workspace state.
6. The recursive `Interpreter` remains available as a compatibility API and a parity reference.
7. The code generator maps typed IR to a selected target (currently Python, JavaScript, and Dart are represented in codegen).

The VM is platform-neutral. The editor owns scheduling and presentation; core does not depend on Flutter timers, widgets, or UI callbacks.

## 4. Architectural layers

### Language definition

A block definition describes a language construct: its stable type, user-facing label, visual category, defaults, inputs/slots, and lowering behavior. Definitions belong to the language/extension layer, not to a particular widget.

### Workspace and editor

The workspace owns user editing state: block placement, connection editing, undo/redo, persistence, and run/challenge interactions. It should manipulate language-defined blocks without owning their semantics.

For interactive execution, the workspace is also the VM host. It implements the turtle capability, schedules instruction stepping on the UI isolate, exposes variable/trace state to inspectors, and captures execution checkpoints. Its history currently retains at most 250 checkpoints.

### Visual system

The design system maps shape definitions to painting and layout. Shape geometry, hit-testing, snapping, and input placement should share one source of truth through explicit geometry and named connection anchors.

### Connector engine

Connector compatibility is modeled independently from pixels and painter paths. The core language model rejects invalid connections; editor affordances communicate the same compatibility rules during interaction.

### Compiler and IR

The compiler lowers editable blocks into a typed IR. The IR is the stable boundary between the visual editor and execution backends. It must not contain Flutter types or depend on widget state.

### Validation

Validation should report stable diagnostic codes, human-readable messages, and source block identifiers where available. Runtime instruction limits remain a last-resort guard, not a substitute for static validation.

### Runtime and generators

The recursive interpreter and source generators consume typed IR. The interactive editor path compiles that IR to bytecode and executes it with the explicit VM. Runtime-only operations and target-specific templates are registered at their respective boundaries. A target that cannot represent a construct must report an explicit unsupported-feature diagnostic rather than silently generating incorrect code.

### Resumable execution VM

The core VM owns its program counter, variables, loop frames, status, instruction count, source trace, and structured diagnostic. `step()` executes at most one bytecode instruction; hosts decide when to call it again. `resume()` continues from the stored program counter rather than replaying prior instructions.

A `MachineSnapshot` restores VM-owned state. The editor additionally captures its built-in turtle position, heading, drawing lines, spoken output, and turtle state map in a workspace checkpoint. Back/Forward navigation restores both layers without re-executing instructions.

Execution checkpoints are initially tied to the exact compiled program. On an edit, the editor now attempts a conservative compatibility proof for each checkpoint in history order. It preserves only the contiguous prefix whose executed bytecode instructions, control-flow destinations, active loop frames, and instruction boundaries remain identical. Snapshot rebasing is a separate core operation bound to the exact old/new program pair and snapshot that was analyzed; it refreshes trace, diagnostic, and loop-frame source IDs for the new program. If compilation, analysis, or rebasing fails, the editor retains the established full-invalidation behavior.

The analyzer accepts custom operations in a preserved prefix only when the old machine's captured operation registration and the new registry both declare the same deterministic, pure semantic version. Legacy operations without metadata and all workspace-state or external effects remain incompatible. It also does not attempt heuristic instruction alignment or remap changed control-flow destinations. When a previously completed program is extended after its final checkpoint, the rebased checkpoint becomes resumable at the new instruction boundary.

This is reversible only for state explicitly captured by the workspace adapter: VM state plus built-in turtle position, heading, drawing lines, spoken output, and the turtle state map. Extension operations declare an effect class, determinism, and semantic version. Only operations explicitly marked deterministic and pure with a non-empty semantic version can participate in checkpoint compatibility; the analyzer requires the same version in both revisions. Legacy operations default to unknown effects. Workspace-state and external operations remain incompatible because no extension snapshot-participant API exists yet. These declarations are an extension-author contract, not runtime sandboxing: an operation that falsely claims purity can still violate the guarantee. See [ADR 0001](adr/0001-resumable-execution-vm.md) and [ADR 0002](adr/0002-source-aware-checkpoint-compatibility.md).

## 5. Target architecture

The following is a logical view, not a claim that each box exists as a separate package or class.

```text
             Built-in language       Extensions
                    |                    |
                    +------ Definitions -+
                              |
                       Block Registry
                              |
                       Workspace Model
                              |
                       Language Compiler
                              |
                           Typed IR
                              |
                  +-----------+-----------+
                  |                       |
             BytecodeCompiler         Generator Registry
                  |                       |
             BytecodeProgram        Dart / Python / JS / ...
                  |
              AnyamMachine
                  |
          Workspace host adapter
          (turtle + checkpoints)
                  |
        Editor scheduling / inspectors

       Recursive Interpreter remains a core
              compatibility API.
```

## 6. Dependency rules

- Core language packages must not depend on Flutter UI packages.
- Editor and app packages may depend on core and design-system packages.
- Design-system code may render language-defined shapes but must not define execution semantics.
- Extensions depend on the public core extension API; core must not import concrete extension packages.
- Code generators depend on the IR and target abstractions, not on editor widgets.
- The VM and bytecode remain platform-neutral; scheduling and rendering belong to the host.
- Shared serialized formats must be versioned and tested independently of UI implementation.

## 7. Key contracts to stabilize

1. **Identity:** block and IR source identifiers survive save/load and are not regenerated on every decode.
2. **Serialization:** every persisted format declares a schema version and has explicit migration behavior.
3. **Connections:** endpoint kinds, directions, and compatibility rules are machine-readable and testable.
4. **Shapes:** geometry exposes named anchors and hit regions in addition to a paint path.
5. **Lowering:** every supported block lowers deterministically or emits a diagnostic.
6. **IR:** nodes have stable serialization and source mapping.
7. **Extensions:** extension IDs and versions are stable; registration collisions and missing dependencies fail clearly. Runtime operations additionally declare effects, determinism, and a semantic version; checkpoint reuse accepts only matching deterministic pure operations.
8. **Targets:** generators declare supported language features and fail clearly on unsupported constructs.
9. **Execution history:** every checkpoint identifies its bytecode program and captures all host state it claims can be restored.

## 8. Implementation strategy

Do not attempt a wholesale rewrite. Introduce contracts around the working implementation, add compatibility adapters, and migrate one concern at a time. The [roadmap](../ROADMAP.md) sequences this work.
