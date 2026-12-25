import 'ir.dart';

// Existing language model and compiler remain independent of Flutter.

abstract interface class Turtle {
  void move(num steps);
  void turn(num degrees);
  void say(String text);
  Map<String, Object> get state;
}

class Op {
  const Op(this.run, this.templates);
  final void Function(Turtle, Map<String, num>) run;
  final Map<String, String> templates;
}

class Block {
  Block(this.id, this.type, this.values,
      [this.slots = const {}, this.inputs = const {}, this.at]);
  final (double, double)? at;
  Block place((double, double)? to) =>
      Block(id, type, values, slots, inputs, to);
  final Map<String, Block> inputs;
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
            e.key: [for (final b in e.value) b.toJson()]
        },
      };
  Block copyWith(
          {Map<String, String>? values,
          Map<String, List<Block>>? slots,
          Map<String, Block>? inputs}) =>
      Block(id, type, values ?? this.values, slots ?? this.slots,
          inputs ?? this.inputs, at);
}

class CompileDiagnostic {
  const CompileDiagnostic({required this.code, required this.message, this.blockId});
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

  List<Stmt> lower(List<Block> blocks) =>
      [for (final b in blocks) _lowerStatement(b)];

  Stmt _lowerStatement(Block block) {
    try {
      final lowered = registry[block.type].lower(block, this);
      if (lowered is! Stmt) {
        throw CompileError('Block is not a statement.', code: 'invalid_statement');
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
      throw CompileError('Input is not a value.', code: 'invalid_input',
          blockId: p.id);
    }
    return lowered;
  }

  Compare condition(Block b, String key) {
    final p = b.inputs[key];
    if (p == null) {
      throw CompileError('Drop a comparison into the If block.',
          code: 'missing_condition', blockId: b.id);
    }
    final lowered = _lowerInput(p);
    if (lowered is! Compare) {
      throw CompileError('Input is not a comparison.', code: 'invalid_condition',
          blockId: p.id);
    }
    return lowered;
  }
}

/// Semantic connector categories shared by the compiler and editor.
enum ConnectorKind { statement, reporter, boolean }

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
      this.type, this.label, this.shape, this.color, this.defaults, this.lower,
      {this.slots = const [], this.options = const {}});
  final List<String> slots;
  final Map<String, List<String>> options;
  final String type, label, shape;
  final int color;
  final Map<String, String> defaults;
  final Object Function(Block, Scope) lower;

  // Kept for source compatibility with existing editor integrations.
  String get kind =>
      shape == 'reporter' || shape == 'boolean' ? shape : 'statement';

  ConnectorSpec get outputConnector => ConnectorSpec(
        switch (kind) {
          'reporter' => ConnectorKind.reporter,
          'boolean' => ConnectorKind.boolean,
          _ => ConnectorKind.statement,
        },
        ConnectorDirection.output,
      );

  ConnectorSpec? inputConnector(String key) {
    final kind = socket(key);
    if (kind == null) return null;
    return ConnectorSpec(
      kind == 'boolean' ? ConnectorKind.boolean : ConnectorKind.reporter,
      ConnectorDirection.input,
    );
  }

  // Kept as a compatibility adapter while callers migrate to ConnectorSpec.
  String? socket(String key) => key == 'name' || options.containsKey(key)
      ? null
      : (key == 'condition' ? 'boolean' : 'reporter');
}

class BlockRegistry {
  final _defs = <String, BlockDef>{};
  final ops = <String, Op>{};
  void register(BlockDef d) {
    if (_defs.containsKey(d.type)) throw StateError('Duplicate ${d.type}');
    _defs[d.type] = d;
  }

  BlockDef operator [](String type) =>
      _defs[type] ?? (throw CompileError('Unknown block: $type'));
  Iterable<BlockDef> get all => _defs.values;

  Program compile(List<Block> blocks) => Program(Scope(this).lower([
        for (final b in blocks)
          if (b.at == null) b
      ]));
}
).hasMatch(n)) {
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

  List<Stmt> lower(List<Block> blocks) =>
      [for (final b in blocks) _lowerStatement(b)];

  Stmt _lowerStatement(Block block) {
    try {
      final lowered = registry[block.type].lower(block, this);
      if (lowered is! Stmt) {
        throw CompileError('Block is not a statement.', code: 'invalid_statement');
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
      throw CompileError('Input is not a value.', code: 'invalid_input',
          blockId: p.id);
    }
    return lowered;
  }

  Compare condition(Block b, String key) {
    final p = b.inputs[key];
    if (p == null) {
      throw CompileError('Drop a comparison into the If block.',
          code: 'missing_condition', blockId: b.id);
    }
    final lowered = _lowerInput(p);
    if (lowered is! Compare) {
      throw CompileError('Input is not a comparison.', code: 'invalid_condition',
          blockId: p.id);
    }
    return lowered;
  }
}

/// Semantic connector categories shared by the compiler and editor.
enum ConnectorKind { statement, reporter, boolean }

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
      this.type, this.label, this.shape, this.color, this.defaults, this.lower,
      {this.slots = const [], this.options = const {}});
  final List<String> slots;
  final Map<String, List<String>> options;
  final String type, label, shape;
  final int color;
  final Map<String, String> defaults;
  final Object Function(Block, Scope) lower;

  // Kept for source compatibility with existing editor integrations.
  String get kind =>
      shape == 'reporter' || shape == 'boolean' ? shape : 'statement';

  ConnectorSpec get outputConnector => ConnectorSpec(
        switch (kind) {
          'reporter' => ConnectorKind.reporter,
          'boolean' => ConnectorKind.boolean,
          _ => ConnectorKind.statement,
        },
        ConnectorDirection.output,
      );

  ConnectorSpec? inputConnector(String key) {
    final kind = socket(key);
    if (kind == null) return null;
    return ConnectorSpec(
      kind == 'boolean' ? ConnectorKind.boolean : ConnectorKind.reporter,
      ConnectorDirection.input,
    );
  }

  // Kept as a compatibility adapter while callers migrate to ConnectorSpec.
  String? socket(String key) => key == 'name' || options.containsKey(key)
      ? null
      : (key == 'condition' ? 'boolean' : 'reporter');
}

class BlockRegistry {
  final _defs = <String, BlockDef>{};
  final ops = <String, Op>{};
  void register(BlockDef d) {
    if (_defs.containsKey(d.type)) throw StateError('Duplicate ${d.type}');
    _defs[d.type] = d;
  }

  BlockDef operator [](String type) =>
      _defs[type] ?? (throw CompileError('Unknown block: $type'));
  Iterable<BlockDef> get all => _defs.values;

  Program compile(List<Block> blocks) => Program(Scope(this).lower([
        for (final b in blocks)
          if (b.at == null) b
      ]));
}
