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
