# Anyam Language Specification v1 — draft

**Status:** proposed baseline for discussion and incremental implementation.

This document defines the minimum contracts Anyam should stabilize before promising long-term project and extension compatibility. It does not assert that every item is implemented today.

## 1. Design goals

- Keep language semantics independent from Flutter and editor presentation.
- Make saved projects deterministic and forward-identifiable.
- Give the compiler, interpreter, and generators a shared typed representation.
- Make extension contributions explicit and collision-safe.
- Provide diagnostics instead of silently accepting malformed programs.

## 2. Terminology

- **Block definition:** metadata and behavior describing a language construct.
- **Block instance:** a user's serialized/editor instance of a definition.
- **Connection:** a relationship between compatible block endpoints.
- **Extension:** a package that registers a cohesive set of language contributions.
- **IR:** the typed intermediate representation produced by lowering.
- **Target:** an execution or source-generation backend.

## 3. Identity and names

Every block definition MUST have a stable, namespaced type identifier. New definitions SHOULD use `<extension-id>/<local-name>` (for example, `core/move` or `control/repeat`). Existing identifiers may be retained for compatibility and migrated deliberately.

Every block instance MUST have a stable ID that survives serialization round trips. Decoding MUST NOT silently replace a valid persisted ID. A missing ID in legacy data may be generated during migration, with the migration recorded or otherwise made deterministic where practical.

Extension IDs MUST be globally unique within a project and SHOULD use reverse-domain or publisher-qualified naming when the ecosystem grows.

## 4. Block definitions

A block definition SHOULD describe:

- stable type ID and display label;
- category/color metadata;
- default field values;
- named input and statement slots;
- connector kind and direction for each endpoint;
- validation constraints;
- lowering from a block instance to IR;
- optional extension runtime and target-generation contributions.

Presentation metadata is descriptive. It MUST NOT be the sole source of language validation.

## 5. Connections and slots

A connection endpoint has a kind and direction. The initial vocabulary SHOULD include:

- `statement`: sequential statement flow;
- `value`: expression input/output;
- `next`: statement continuation;
- `previous`: statement predecessor;
- `input`: value input;
- `output`: value output.

The exact enum representation may differ in Dart, but serialized values must be stable.

A connection is valid only when its endpoint directions are complementary and the language's compatibility policy accepts their kinds. A visual snap candidate is not proof of semantic validity. The compiler MUST validate connections before lowering.

## 6. Program and project serialization

Persisted project data MUST include a top-level schema version. The format SHOULD distinguish project/workspace serialization from executable IR serialization.

A project representation SHOULD contain:
- format identifier;
- schema version;
- block instances and stable IDs;
- field values;
- connection references;
- optional workspace metadata that does not affect program meaning.

Readers MUST reject unknown major schema versions with an actionable error. Compatible older versions SHOULD be migrated through explicit, tested migration steps. Writers SHOULD emit the latest supported schema.

Serialization MUST be deterministic for equivalent program state, excluding explicitly documented volatile metadata.

## 7. Intermediate representation

The IR MUST represent language meaning without editor or Flutter dependencies. It SHOULD include:

- expression and statement node families;
- explicit program entry points;
- stable source references back to block IDs;
- deterministic serialization with a schema version;
- a diagnostic model for invalid or unsupported constructs.

The current IR already has basic expression and statement families. The specification does not prescribe a premature full node inventory; new nodes should be introduced alongside interpreter, generator, and serialization behavior.

## 8. Compilation and diagnostics

Compilation SHOULD be a pipeline:

1. decode and migrate project data;
2. validate block identity, fields, slots, and connections;
3. lower valid blocks into IR;
4. validate IR invariants;
5. return a compilation result containing either a program or diagnostics.

Diagnostics SHOULD include a stable code, severity, message, and optional block/source reference. Compilation MUST NOT silently drop malformed connected structures. Existing behavior that ignores loose top-level fragments should be made explicit and covered by tests.

## 9. Runtime semantics

The interpreter MUST execute only validated IR. Runtime operations registered by extensions MUST have stable names and documented argument/result behavior.

Execution SHOULD support:
- configurable instruction/step limits;
- cancellation;
- structured runtime errors;
- observable execution events for stepping/debugging;
- deterministic behavior for the same program and inputs where feasible.

A host application may supply capabilities such as drawing or motion, but those capabilities must be injected rather than accessed through global UI state.

## 10. Code generation

Each generator target SHOULD declare:
- stable target ID and version;
- supported IR features;
- output format and options;
- operation/template mappings;
- diagnostics for unsupported features.

Generated output SHOULD be deterministic. Templates must not become a second, undocumented definition of language semantics.

## 11. Extension compatibility

An extension manifest SHOULD declare ID, version, display name, compatibility range for the Anyam language/SDK, dependencies, and contributed capabilities. Runtime loading of arbitrary untrusted Dart code is out of scope for this specification. The initial supported model remains compiled Dart packages registered by the host application.

## 12. Compatibility policy

- Serialized identifiers are public contracts once released.
- Breaking changes require a schema/extension API version increment and migration notes.
- Deprecated identifiers remain readable for a documented transition period.
- The compiler and runtime must agree on operation semantics.
- Any behavior not specified here remains an open design decision until covered by tests and documentation.

## 13. Conformance milestones

A v1 implementation is conformant when:
- block IDs survive save/load;
- project and IR formats are versioned;
- malformed connections and missing inputs produce diagnostics;
- equivalent projects serialize deterministically;
- extension registration detects duplicate IDs;
- interpreter and generators consume the same validated IR;
- unsupported generator features produce explicit diagnostics;
- migration tests cover each supported prior schema.

## Implemented events

`clicked` is a hat block. Its handlers are stored under `on` in the IR. They run after Start finishes, share its variables and turtle, and clicks during a run are ignored.
