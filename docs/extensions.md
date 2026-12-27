# Anyam extensions

## 1. Current model

Extensions are compiled Dart packages. Each extension implements the core
`AnyamExtension` registration boundary, declares a stable reverse-domain ID,
and contributes block definitions and, where applicable, runtime/code-generation
operations. The app explicitly imports and registers the built-in extension
packages.

This is an explicit registration model, not a general-purpose runtime plugin
loader. Anyam does not download or execute arbitrary Dart extension code.

## 2. Extension identity

Every extension must expose a stable ID:

~~~dart
class MotionExtension implements AnyamExtension {
  @override
  String get id => 'org.example.anyam.motion';

  @override
  void register(BlockRegistry registry) {
    // Contribute definitions and operations.
  }
}
~~~

Use a reverse-domain identifier and keep it stable across releases. Do not use
display names, package versions, or mutable labels as IDs. Register each
extension once in a registry. Duplicate or malformed IDs are rejected.

## 3. Registration behavior

Use `buildRegistry` to construct the application registry:

~~~dart
final registry = buildRegistry([
  MotionExtension(),
  ControlExtension(),
]);
~~~

Each extension is first evaluated in an isolated staging registry. Its
contributions are committed only after registration completes and all
collisions have been checked. A failure leaves the destination registry
unchanged.

- Duplicate extension IDs are rejected.
- Duplicate block types across extensions are rejected.
- Duplicate operation names are rejected; existing operations are never
  silently replaced.
- Block types and operation names are separate namespaces. A custom block may
  intentionally lower to a custom IR operation with the same name.
- Blank block types and operation names are invalid.

For extensions that contribute custom IR operations, prefer the explicit
`registerOperation(name, op)` method. The `ops` map remains available for
compatibility, but now enforces the same duplicate and blank-name checks.

## 4. Contributing runtime and generator behavior

Register all required runtime operations for blocks that lower to custom IR
operations. An operation contains its interpreter implementation and
per-language source templates:

~~~dart
registry.registerOperation(
  'pulse',
  Op(
    (turtle, args) => turtle.say('pulse ${args['count']}'),
    {
      'Python': 'print("pulse {{count}}")',
      'JavaScript': 'console.log("pulse {{count}}");',
    },
  ),
);
~~~

Provide templates only for targets that can faithfully represent the behavior.
The generator reports unsupported operations rather than emitting misleading
source. Runtime behavior and generated source templates are separate
contributions and must both be tested.

## 5. Authoring principles

- Give every extension a focused responsibility and stable identity.
- Keep block semantics in the extension/core language layer; keep Flutter
  widgets in presentation packages.
- Avoid relying on registration order.
- Test registration, lowering, runtime behavior, serialization, and code
  generation.
- Do not execute arbitrary downloaded Dart code as an extension.

## 6. Future manifest and lifecycle

A future extension package may include an `anyam_extension.yaml` manifest:

~~~yaml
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
~~~

This is illustrative and is not a supported manifest schema. Compatibility
ranges, dependency resolution, and manifest validation remain future work.
The current host should continue to import compiled extension packages and
register their objects explicitly.

## 7. Compatibility expectations

- Extension IDs and contributed block IDs should remain stable.
- Breaking changes to extension-facing interfaces require migration guidance.
- A block must not be considered executable unless its required runtime
  operation is registered.
- A target generator must report unsupported extension behavior.
