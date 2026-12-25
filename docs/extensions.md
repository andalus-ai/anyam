# Anyam extensions

## 1. Current model

Extensions are currently compiled Dart packages. Each extension implements the core `AnyamExtension` registration boundary and contributes block definitions and, where applicable, runtime/code-generation operations to a registry. The app explicitly imports and registers the built-in extension packages.

This is a good initial model: core owns the extension interface, while concrete extensions remain outside core. It is not yet a general-purpose runtime plugin loader.

## 2. Authoring principles

- Give every extension a focused responsibility and stable identity.
- Keep block semantics in the extension/core language layer; keep Flutter widgets in presentation packages.
- Register all required runtime operations for blocks that lower to custom IR operations.
- Register generator mappings where a target can represent the behavior.
- Avoid relying on registration order. If order matters, declare and validate it.
- Test registration, lowering, runtime behavior, serialization, and code generation.
- Do not execute arbitrary downloaded Dart code as an extension.

## 3. Proposed manifest

A future extension package may include an `anyam_extension.yaml` manifest:

```yaml
id: org.example.anyam.motion
name: Motion
version: 1.0.0
anyam:
  language: ^1.0.0
  sdk: ^1.0.0
dependencies: []
contributes:
  blocks:
    - motion/move
    - motion/turn
  runtime_ops:
    - motion.move
  generators:
    - python
    - javascript
```

This is illustrative and not a currently supported manifest schema. The exact schema and dependency-resolution policy are open decisions.

## 4. Proposed lifecycle

A future extension manager should:

1. read and validate manifests;
2. resolve extension and Anyam SDK compatibility;
3. detect duplicate IDs and dependency cycles;
4. construct an isolated registration context;
5. register definitions, runtime operations, and generator contributions;
6. expose diagnostics when registration fails.

For now, the host app should continue to register compiled extension objects explicitly.

## 5. Compatibility expectations

- Extension IDs and contributed block IDs should be stable.
- Extensions should declare which language/SDK versions they support once manifests exist.
- Breaking changes to extension-facing interfaces require migration guidance.
- A block must not be considered executable unless the required runtime operation is registered.
- A target generator must report unsupported extension behavior rather than emit misleading code.
