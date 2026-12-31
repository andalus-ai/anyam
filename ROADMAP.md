# Anyam roadmap

This roadmap is a sequencing proposal, not a release-date commitment. It favors strengthening the current implementation incrementally over replacing it wholesale.

## Guiding priorities

1. Preserve the working editor, interpreter, extensions, and generators.
2. Stabilize persistence and language contracts before expanding the ecosystem.
3. Make invalid programs diagnosable at compile time.
4. Keep visuals, semantics, runtime, and targets independently evolvable.
5. Prove each architectural layer with tests before adding more abstraction.

## Phase 0 — Baseline and quality gates

- [x] Document package responsibilities and dependency rules.
- [x] Establish a repeatable workspace-wide format, analyze, and test workflow.
- [ ] Add focused tests for registry construction, block serialization, lowering, interpreter behavior, and code generation.
- [x] Record current serialized examples as compatibility fixtures.

**Exit criteria:** contributors can run the relevant checks and understand the current program pipeline.

## Phase 1 — Stable project and block model

- [x] Preserve block IDs through JSON serialization and decoding.
- [x] Add explicit project/workspace schema versioning.
- [x] Define migration behavior for existing version-1 workspace data.
- [ ] Add validation for missing definitions, invalid fields, and malformed connections.
- [x] Add deterministic serialization tests.

**Exit criteria:** save/load round trips preserve block identity and equivalent project state; invalid data produces actionable diagnostics.

## Phase 2 — Language and IR contracts

- [ ] Adopt the language specification as a versioned design contract.
- [x] Add stable source references to IR nodes/statements.
- [ ] Version IR serialization independently from workspace serialization.
- [ ] Introduce structured compilation results and diagnostic codes.
- [ ] Validate IR invariants before interpretation or generation.
- [x] Make loose/orphan block behavior explicit and tested.

**Exit criteria:** the same validated IR can be consumed by the interpreter and each generator, with diagnostics traceable to source blocks.

## Phase 3 — Connector and visual shape systems

- [x] Define connector kinds, directions, and compatibility rules.
- [ ] Extract connector validation/snap decisions from editor gestures.
- [x] Replace the global shape lookup with a shape registry.
- [ ] Define shared shape geometry, input positions, hit regions, and named connection anchors.
- [x] Test connector compatibility independently of Flutter painting.

**Exit criteria:** painting, hit-testing, snapping, and compiler validation agree on connection geometry and semantics.

## Phase 4 — Runtime and debugging

- [ ] Separate host capabilities from interpreter semantics.
- [ ] Add cancellation and structured runtime errors.
- [ ] Make step limits configurable.
- [ ] Add execution events/source maps for stepping and highlighting.
- [x] Define deterministic runtime operation contracts for extensions (versioned effect metadata; only deterministic pure operations are checkpoint-compatible).
- [x] Make step limits configurable.
- [x] Add execution events/source maps for stepping and highlighting.
- [ ] Define deterministic runtime operation contracts for extensions.
- [x] Record VM and built-in workspace state at instruction boundaries for reversible editor history.
- [x] Add Back/Forward navigation over recorded execution checkpoints.
- [x] Continue execution from a historical checkpoint, truncating the abandoned future branch.
- [x] Invalidate stale execution history when the edited program changes, including undo/redo.
- [x] Compile typed IR into deterministic flat bytecode with source block mappings.
- [x] Add an explicit VM with program counter, variable store, and loop-frame stack.
- [x] Support pause, resume, and single-instruction stepping at VM instruction boundaries.
- [x] Add complete VM-state snapshots; require a host adapter before promising reversible external effects.
- [x] Prove interpreter/VM parity for supported built-in statements and custom operations (representative nested control-flow and extension-effect coverage).
- [x] Specify conservative source-aware checkpoint compatibility rules ([ADR 0002](docs/adr/0002-source-aware-checkpoint-compatibility.md)).
- [x] Add semantic instruction fingerprints and pure compatibility analysis.
- [x] Validate active control-flow/loop-frame mappings and proof-bound snapshot rebasing.
- [x] Recompile edited programs and preserve/resume only the contiguous history prefix proven compatible with source edits; retain full invalidation as the fallback.
- [x] Deprecate the legacy Interpreter API and document migration to AnyamMachine.

**Exit criteria:** programs can pause and resume without replaying prior instructions; one step executes at most one instruction; snapshots restore VM control-flow state; edited programs reuse checkpoints only when bytecode, control context, data dependencies, and host effects are proven compatible.

## Phase 5 — Code generation

- [x] Introduce an explicit generator target registry.
- [x] Declare target feature support and unsupported-feature diagnostics.
- [x] Add golden tests for Dart, Python, and JavaScript output.
- [x] Verify deterministic output for equivalent IR.
- [x] Document and test custom operation/template registration and unsupported-target diagnostics.

**Exit criteria:** generators either emit correct deterministic output or explain exactly which feature is unsupported.

## Phase 6 — Extension ecosystem

- [x] Define runtime-operation effect classes, determinism declarations, and semantic-version compatibility for checkpoint reuse.
- [ ] Define package-level extension IDs, versioning, and compatibility policy.
- [ ] Specify and validate an extension manifest.
- [ ] Add dependency-cycle checks if compiled extensions gain declared dependencies.
- [ ] Publish a small extension authoring SDK/example.
- [ ] Add compatibility tests across supported language/SDK versions.

**Exit criteria:** compiled extensions can be discovered, validated, and registered predictably without arbitrary runtime code execution.

## Phase 7 — Learning experience

- [x] Challenges with difficulty levels, hints and saved progress.
- [x] Named projects, a stage-click event and generated-code highlighting.
- [ ] Watch children use the app and record where they get stuck.
- [ ] Decide on more events and code-to-block editing from those findings.

**Exit criteria:** a child solves the Square challenge without adult help.

## Next work, in order

1. Keep every test folder in CI passing, and require CI before merging to main.
2. Merge or close open pull requests and stale branches.
3. Validate the legacy Interpreter deprecation and migration guide against downstream API usage.
4. Try the app with children (Phase 7).
5. Revisit extension manifests only when outside authors need package discovery and dependency resolution.

## Not in the initial scope

- Arbitrary runtime downloading/execution of Dart extensions.
- A full rewrite of the editor or interpreter.
- Premature optimization before profiling.
- A promise that all proposed IR nodes or targets are supported.
