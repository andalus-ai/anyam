import 'dart:collection';

import 'ir.dart';

/// Block registry, workspace model and compiler (workspace -> IR).

abstract interface class Turtle {
  void move(num steps);
  void turn(num degrees);
  void say(String text);
  Map<String, Object> get state; // e.g. pen, for extensions
}

/// Observable effects an extension operation may perform at runtime.
enum OpEffect {
  /// No declared contract. Such operations are never checkpoint-compatible.
  unknown,

  /// Deterministic computation with no host or external side effects.
  pure,

  /// Mutates host state that is not yet covered by a snapshot participant API.
  workspaceState,

  /// Performs effects outside the workspace snapshot boundary.
  external,
}

/// Runtime and generator implementation for one custom operation.
///
/// [semanticVersion] is an author-maintained compatibility identity. Bump it
/// whenever the operation's runtime meaning changes. A version alone is not
/// sufficient: checkpoint reuse additionally requires an explicit pure,
/// deterministic effect declaration.
class Op {
  const Op(
    this.run,
    this.templates, {
    this.semanticVersion,
    this.effect = OpEffect.unknown,
    this.deterministic = false,
  });

  final void Function(Turtle, Map<String, num>) run;
  final Map<String, String> templates;
  final String? semanticVersion;
  final OpEffect effect;
  final bool deterministic;

  /// Whether this operation has enough metadata for safe checkpoint reuse.
  bool get checkpointCompatible =>
      effect == OpEffect.pure &&
      deterministic &&
      semanticVersion != null &&
      semanticVersion!.trim().isNotEmpty;
}

class Block {
  Block(
    this.id,
    this.type,
    this.values, [
    this.slots = const {},
    this.inputs = const {},
    this.at,
  ]);
  final (double, double)? at; // set when loose on the canvas
  Block place((double, double)? to) =>
      Block(id, type, values, slots, inputs, to);
  final Map<String, Block> inputs; // plugged value blocks
  final String id, type;
  final Map<String, String> values;
  final Map<String, List<Block>> slots;
  Map<String, Object> toJson() => {
    'id': id,
    'type': type,
    'values': values,
    if (at != null) 'at': [at!.$1, at!.$2],
    'inputs': {for (final e in inputs.entries) e.key: e.value.toJson()},
    'slots': {
      for (final e in slots.entries)
        e.key: [for (final b in e.value) b.toJson()],
    },
  };
  Block copyWith({
    Map<String, String>? values,
    Map<String, List<Block>>? slots,
    Map<String, Block>? inputs,
  }) => Block(
    id,
    type,
    values ?? this.values,
    slots ?? this.slots,
    inputs ?? this.inputs,
    at,
  );
}

class CompileDiagnostic {
  const CompileDiagnostic({
    required this.code,
    required this.message,
    this.blockId,
  });
  final String code;
  final String message;
  final String? blockId;
}

class CompileError implements Exception {
  CompileError(this.message, {this.code = 'compile_error', this.blockId});
  final String message;
  final String code;
  final String? blockId;
  CompileDiagnostic get diagnostic =>
      CompileDiagnostic(code: code, message: message, blockId: blockId);
  @override
  String toString() => message;
}

class Scope {
  Scope(this.registry);
  final BlockRegistry registry;
  final variables = <String>{};

  String name(String raw) {
    final n = raw.trim();
    if (!RegExp(r'^[A-Za-z_]\w*$').hasMatch(n)) {
      throw CompileError('"$raw" is not a variable name. Start with a letter.');
    }
    return n;
  }

  Expr expr(String raw) {
    final n = num.tryParse(raw.trim());
    if (n != null && n.isFinite) return NumLit(n);
    final v = name(raw);
    if (!variables.contains(v)) throw CompileError('Set "$v" before using it.');
    return VarRef(v);
  }

  List<Stmt> lower(List<Block> blocks) => [
    for (final b in blocks) _lowerStatement(b),
  ];

  Stmt _lowerStatement(Block block) {
    try {
      final lowered = registry[block.type].lower(block, this);
      if (lowered is! Stmt) {
        throw CompileError(
          'Block is not a statement.',
          code: 'invalid_statement',
        );
      }
      return lowered;
    } on CompileError catch (error) {
      if (error.blockId != null) rethrow;
      throw CompileError(error.message, code: error.code, blockId: block.id);
    }
  }

  Object _lowerInput(Block block) {
    try {
      return registry[block.type].lower(block, this);
    } on CompileError catch (error) {
      if (error.blockId != null) rethrow;
      throw CompileError(error.message, code: error.code, blockId: block.id);
    }
  }

  Expr input(Block b, String key) {
    final p = b.inputs[key];
    if (p == null) return expr(b.values[key]!);
    final lowered = _lowerInput(p);
    if (lowered is! Expr) {
      throw CompileError(
        'Input is not a value.',
        code: 'invalid_input',
        blockId: p.id,
      );
    }
    return lowered;
  }

  Compare condition(Block b, String key) {
    final p = b.inputs[key];
    if (p == null) {
      throw CompileError(
        'Drop a comparison into the If block.',
        code: 'missing_condition',
        blockId: b.id,
      );
    }
    final lowered = _lowerInput(p);
    if (lowered is! Compare) {
      throw CompileError(
        'Input is not a comparison.',
        code: 'invalid_condition',
        blockId: p.id,
      );
    }
    return lowered;
  }
}

/// Semantic connector categories shared by the compiler and editor.
enum ConnectorKind { statement, reporter, boolean, event }

/// Direction is expressed from the block's perspective.
enum ConnectorDirection { input, output }

class ConnectorSpec {
  const ConnectorSpec(this.kind, this.direction);
  final ConnectorKind kind;
  final ConnectorDirection direction;
}

/// Pure compatibility rules; deliberately contains no Flutter/editor types.
class ConnectorRules {
  static bool canConnect(ConnectorSpec output, ConnectorSpec input) =>
      output.direction == ConnectorDirection.output &&
      input.direction == ConnectorDirection.input &&
      output.kind == input.kind;
}

/// Add a block to the language by registering one of these.
class BlockDef {
  const BlockDef(
    this.type,
    this.label,
    this.shape,
    this.color,
    this.defaults,
    this.lower, {
    this.slots = const [],
    this.options = const {},
  });
  final List<String> slots; // nested statement lists
  final Map<String, List<String>> options; // dropdown inputs
  final String type, label, shape; // label uses {input} placeholders
  final int color;
  final Map<String, String> defaults;
  final Object Function(Block, Scope) lower; // Stmt, Expr or Compare

  /// Connector contract: what this block is, and what each input accepts.
  // Compatibility adapter for integrations that still use string kinds.
  String get kind =>
      shape == 'hat'
          ? 'event'
          : shape == 'reporter' || shape == 'boolean'
          ? shape
          : 'statement';

  ConnectorSpec get outputConnector => ConnectorSpec(switch (kind) {
    'reporter' => ConnectorKind.reporter,
    'boolean' => ConnectorKind.boolean,
    'event' => ConnectorKind.event,
    _ => ConnectorKind.statement,
  }, ConnectorDirection.output);

  ConnectorSpec? inputConnector(String key) {
    final inputKind = socket(key);
    if (inputKind == null) return null;
    return ConnectorSpec(
      inputKind == 'boolean' ? ConnectorKind.boolean : ConnectorKind.reporter,
      ConnectorDirection.input,
    );
  }

  String? socket(String key) =>
      key == 'name' || options.containsKey(key)
          ? null
          : (key == 'condition' ? 'boolean' : 'reporter');
}

/// Implement this to add blocks without touching the editor.
///
/// IDs are stable reverse-domain identifiers and identify an extension package.
abstract interface class AnyamExtension {
  String get id;
  void register(BlockRegistry registry);
}

/// Mutable operation map that preserves the legacy map-based extension API
/// while rejecting blank names and accidental replacement.
class _UniqueOperationMap extends MapBase<String, Op> {
  final Map<String, Op> _values = {};

  @override
  Op? operator [](Object? key) => _values[key];

  @override
  void operator []=(String key, Op value) {
    if (key.trim().isEmpty) {
      throw ArgumentError.value(key, 'key', 'Operation name cannot be blank.');
    }
    if (_values.containsKey(key)) {
      throw StateError('Duplicate operation "$key".');
    }
    _values[key] = value;
  }

  @override
  void clear() => _values.clear();

  @override
  Iterable<String> get keys => _values.keys;

  @override
  Op? remove(Object? key) => _values.remove(key);
}

class BlockRegistry {
  final _defs = <String, BlockDef>{};
  final Map<String, Op> ops = _UniqueOperationMap();
  final _extensionIds = <String>{};

  /// IDs of successfully committed extensions, in registration order.
  List<String> get extensionIds => List.unmodifiable(_extensionIds);

  void register(BlockDef definition) {
    if (definition.type.trim().isEmpty) {
      throw ArgumentError.value(
        definition.type,
        'type',
        'Block type cannot be blank.',
      );
    }
    if (_defs.containsKey(definition.type)) {
      throw StateError('Duplicate block type "${definition.type}".');
    }
    _defs[definition.type] = definition;
  }

  /// Registers an extension atomically after validating all contributions.
  ///
  /// Block types and operation names occupy separate namespaces, so an
  /// extension may intentionally contribute a block and operation with the
  /// same name (the common custom-IR pattern).
  void registerExtension(AnyamExtension extension) {
    final id = extension.id.trim();
    if (!RegExp(r'^[a-z][a-z0-9]*(?:[.-][a-z0-9]+)+$').hasMatch(id)) {
      throw ArgumentError.value(
        extension.id,
        'extension.id',
        'Use a stable reverse-domain ID.',
      );
    }
    if (_extensionIds.contains(id)) {
      throw StateError('Duplicate extension ID "$id".');
    }

    // Let the extension build in isolation. A throw here cannot mutate this
    // registry, and duplicate contributions are caught by the staging maps.
    final staging = BlockRegistry();
    extension.register(staging);

    final duplicateBlocks =
        staging._defs.keys.where(_defs.containsKey).toList();
    if (duplicateBlocks.isNotEmpty) {
      throw StateError(
        'Extension "$id" duplicates block types: ${duplicateBlocks.join(', ')}.',
      );
    }
    final duplicateOperations =
        staging.ops.keys.where(ops.containsKey).toList();
    if (duplicateOperations.isNotEmpty) {
      throw StateError(
        'Extension "$id" duplicates operations: ${duplicateOperations.join(', ')}.',
      );
    }

    _defs.addAll(staging._defs);
    ops.addAll(staging.ops);
    _extensionIds.add(id);
  }

  /// Explicit operation registration for extensions that prefer a method.
  void registerOperation(String name, Op operation) {
    ops[name] = operation;
  }

  BlockDef operator [](String type) =>
      _defs[type] ?? (throw CompileError('Unknown block: $type'));
  Iterable<BlockDef> get all => _defs.values;

  /// Start runs first, so variables it sets are visible to event handlers.
  Program compile(List<Block> blocks) {
    final scope = Scope(this);
    bool isEvent(Block b) => _defs[b.type]?.kind == 'event';
    final start = scope.lower([
      for (final b in blocks)
        if (b.at == null && !isEvent(b)) b,
    ]);
    return Program(start, [
      for (final b in blocks)
        if (isEvent(b)) this[b.type].lower(b, scope) as EventHandler,
    ]);
  }
}
