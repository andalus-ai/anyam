# Agent guide

This repository is Anyam, a Dart/Flutter visual programming environment built around a block language, an intermediate representation (IR), an interpreter, code generators, and separately packaged extensions.

## Before changing code

1. Read the relevant package's `README.md`, `pubspec.yaml`, source, and tests before editing.
2. Trace the full path for a feature: block definition/registry → workspace representation → lowering to IR → validation/runtime or code generation.
3. Prefer a small change in the package that owns the behavior. Avoid moving code across package boundaries without an explicit architectural reason.
4. Preserve the current public API unless a change is intentional, documented, and covered by migration notes.
5. Do not assume a proposed architecture in `docs/` is already implemented. The architecture docs distinguish current behavior from target design.

## Repository conventions

- The codebase is Dart/Flutter and uses a monorepo layout:
  - `apps/` contains applications.
  - `packages/` contains reusable core, editor, design-system, codegen, and lesson packages.
  - `extensions/` contains language extensions.
- Keep language semantics in `anyam_core`; keep Flutter presentation in the app/editor/design-system layers.
- Extensions should contribute language capabilities through the existing extension/registry boundary. Avoid coupling core semantics to a particular Flutter screen.
- Keep IR nodes and serialization deterministic. When changing serialized data, consider stable identifiers, schema versions, backwards compatibility, and migration tests.
- Keep code generation target-specific behavior in codegen targets/templates, not in editor widgets.
- Validate block connections and inputs at the language boundary; do not rely only on visual UI constraints.
- Add or update tests for lowering, serialization, runtime behavior, code generation, and extension registration as applicable.

## Change workflow

1. Inspect existing patterns and identify the owning package.
2. State assumptions when behavior is underspecified; do not silently invent language semantics.
3. Implement the smallest coherent change.
4. Run formatting and the relevant tests/analyzers. If the environment cannot run them, say so explicitly.
5. Update docs when public APIs, language behavior, serialization, extension contracts, or package boundaries change.
6. Do not claim tests passed unless they were actually run.

## Documentation principles

- `docs/architecture.md` is the architectural map and marks current implementation versus intended direction.
- `docs/language-spec-v1.md` is a proposed baseline specification, not a claim of complete implementation.
- `docs/extensions.md` describes extension authoring principles and the current compiled-Dart extension model.
- `ROADMAP.md` is directional. Treat phases as sequencing, not release commitments.

## Safety and scope

- Do not commit credentials, tokens, private user data, generated build artifacts, or machine-specific configuration.
- Avoid unrelated refactors and dependency upgrades.
- For breaking changes, include rationale, migration guidance, and tests.
