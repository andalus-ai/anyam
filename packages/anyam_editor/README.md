# Anyam editor

Flutter workspace editor and host runtime for Anyam block programs.

## Runtime

The workspace compiles its validated IR to deterministic bytecode and executes
it with `AnyamMachine`. The editor advances one VM instruction at a time,
yielding to the Flutter event loop between instructions so the stage can repaint
and Stop requests can be handled.

The workspace exposes:

- `active`: source block ID for the most recently executed instruction.
- `runtimeTrace`: instruction visits mapped to source block IDs.
- `variables`: an immutable view of the current VM variable store.
- `runtimeDiagnostic`: structured runtime failure details.
- `runtimeSnapshot`: a VM-owned checkpoint at an instruction boundary.

Snapshots restore VM state only. They do not rewind drawing, speech, or other
external host effects; those require a separate host snapshot/restore contract.

Click event handlers are compiled as their own instruction stream while
preserving the current variable values.

## Development

Run the package checks from the repository workspace:

```sh
cd packages/anyam_editor
flutter test
flutter analyze
```

## Reversible debugging

The workspace records instruction-boundary checkpoints while a program runs.
The output panel's Back and Forward controls navigate those recorded states
without re-executing instructions. Each checkpoint includes VM-owned state and
the editor's built-in turtle position, heading, pen state, drawing segments, and
speech history.

The timeline retains the latest 250 checkpoints for the current run to keep
memory use predictable. It is not a general rollback mechanism for arbitrary
extensions. Side effects performed by extension operations
outside the workspace snapshot contract are not undone when navigating history.
Starting a new run or click-handler execution creates a new timeline.
