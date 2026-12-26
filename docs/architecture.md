# Anyam architecture

## 1. Purpose

Anyam is a visual programming environment. Users assemble blocks in a workspace; the language layer translates those blocks into executable semantics; programs can then run in the interpreter or be emitted as source for supported targets.

The central architectural rule is:

> The language meaning of a program must not depend on how the editor draws or arranges its blocks.

This keeps the editor replaceable, makes extensions composable, and allows execution and code generation to share the same language model.

## 2. Repository map

| Area | Current responsibility |
| --- | --- |
| `packages/anyam_core` | Block definitions/registry, language-facing models, lowering, IR, and interpreter |
| `packages/anyam_editor` | Workspace editing and editor state |
| `packages/anyam_design_system` | Block presentation and shape painting |
| `packages/anyam_codegen` | IR-to-target code generation |
| `packages/anyam_lessons` | Lesson/challenge content |
| `extensions/*` | Additional block families and runtime/codegen operations |
| `apps/anyam_app` | Flutter application composition and extension registration |

The table describes current package placement, not a requirement that all future functionality remain in these exact files.

## 3. Current program flow

1. The app constructs a block registry by registering the built-in extensions.
2. The workspace stores and edits block instances, including their connections and field values.
3. The registry/compiler lowers eligible top-level blocks into the typed IR.
4. The interpreter evaluates the IR, using registered operations for extension-defined behavior.
5. The code generator maps the IR to a selected target (currently Python, JavaScript, and Dart are represented in codegen).

The current implementation is intentionally lightweight. Validation, stable source mapping, schema migration, and connector compatibility need stronger explicit contracts.

## 4. Architectural layers

### Language definition

A block definition describes a language construct: its stable type, user-facing label, visual category, defaults, inputs/slots, and lowering behavior. Definitions belong to the language/extension layer, not to a particular widget.

### Workspace and editor

The workspace owns user editing state: block placement, connection editing, undo/redo, persistence, and run/challenge interactions. It should manipulate language-defined blocks without owning their semantics.

### Visual system

The design system maps shape definitions to painting and layout. The current shape lookup is a global map. The target design is an explicit shape registry with geometry and named connection anchors so painting, hit-testing, snapping, and input placement share one source of truth.

### Connector engine

**Proposed.** A dedicated connector engine should decide whether two connection endpoints are compatible and where they snap. It should model connector kind, direction, and compatibility independently from pixels and painter paths. The UI may provide affordances, but the language model must reject invalid connections too.

### Compiler and IR

The compiler lowers editable blocks into a typed IR. The IR is the stable boundary between the visual editor and execution backends. It should not contain Flutter types or depend on widget state.

### Validation

**Proposed.** Validate structure and types before execution or code generation. Validation should report stable diagnostic codes, human-readable messages, and source block identifiers where available. A runtime step limit remains a useful last-resort guard, not a substitute for static validation.

### Runtime and generators

The interpreter and source generators consume the same validated IR. Runtime-only operations and target-specific templates should be registered at their respective boundaries. A target that cannot represent a construct should report an explicit unsupported-feature diagnostic rather than silently generating incorrect code.

### Resumable execution VM

**Accepted design; implementation is staged.** The recursive interpreter remains the compatibility path while `anyam_core` gains a language-neutral bytecode compiler and explicit VM. The VM owns its program counter, variables, loop frames, status, and source trace. It yields at instruction boundaries, so pause/resume and single-step do not depend on suspended Dart recursion.

A VM snapshot is not automatically a reversible world snapshot: restoring turtle drawings or extension side effects also requires a host-provided snapshot/restore contract. See [ADR 0001](adr/0001-resumable-execution-vm.md).

## 5. Target architecture

The following is a logical view, not a claim that each box already exists as a package or class.

```text
             Built-in language       Extensions
                    |                    |
                    +------ Definitions -+
                              |
                       Block Registry
                              |
          +-------------------+-------------------+
          |                                       |
    Workspace Model                         Shape Registry
          |                                       |
    Connector Engine <-------------------- Geometry/Anchors
          |
    Language Compiler
          |
      Typed IR
          |
    IR Validation
          |
      +---+----------------------+
      |                          |
  Interpreter               Generator Registry
      |                          |
  Runtime Ops             Dart / Python / JS / ...
```

## 6. Dependency rules

- Core language packages must not depend on Flutter UI packages.
- Editor and app packages may depend on core and design-system packages.
- Design-system code may render language-defined shapes but must not define execution semantics.
- Extensions depend on the public core extension API; core must not import concrete extension packages.
- Code generators depend on the IR and target abstractions, not on editor widgets.\n- The VM and bytecode must remain platform-neutral; scheduling and rendering belong to the host.
- Shared serialized formats must be versioned and tested independently of UI implementation.

## 7. Key contracts to stabilize

1. **Identity:** block and IR source identifiers survive save/load and are not regenerated on every decode.
2. **Serialization:** every persisted format declares a schema version and has explicit migration behavior.
3. **Connections:** endpoint kinds, directions, and compatibility rules are machine-readable and testable.
4. **Shapes:** geometry exposes named anchors and hit regions in addition to a paint path.
5. **Lowering:** every supported block lowers deterministically or emits a diagnostic.
6. **IR:** nodes have stable serialization and source mapping.
7. **Extensions:** extension IDs and versions are stable; registration collisions and missing dependencies fail clearly.
8. **Targets:** generators declare supported language features and fail clearly on unsupported constructs.

## 8. Implementation strategy

Do not attempt a wholesale rewrite. Introduce contracts around the working implementation, add compatibility adapters, and migrate one concern at a time. The [roadmap](../ROADMAP.md) sequences this work.
