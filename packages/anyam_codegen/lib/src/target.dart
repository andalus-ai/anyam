/// A target's templates and formatting conventions.
class Target {
  const Target(
    this.templates,
    this.indent, {
    this.emptyBody = '',
    this.indentBody = false,
    this.supportedFeatures,
  });

  final Map<String, String> templates;
  final String indent, emptyBody;
  final bool indentBody;

  /// Features accepted by this target. Null preserves legacy unchecked behavior.
  final Set<CodegenFeature>? supportedFeatures;
}

/// Language-level constructs a source-generation target can emit.
enum CodegenFeature {
  movement,
  variables,
  binaryExpressions,
  conditionals,
  repeat,
  eventHandlers,
  customOperations,
}

/// Stable, validated diagnostic emitted by a source generator.
class CodegenDiagnostic {
  const CodegenDiagnostic({
    required this.code,
    required this.message,
    this.blockId,
  });

  final String code;
  final String message;
  final String? blockId;
}

/// A generation failure that can be surfaced by the editor or CLI.
class CodegenException implements Exception {
  const CodegenException(this.diagnostic) : _diagnostics = null;

  CodegenException.multiple(List<CodegenDiagnostic> values)
    : _diagnostics = List.unmodifiable(values),
      diagnostic = values.first;

  final CodegenDiagnostic diagnostic;
  final List<CodegenDiagnostic>? _diagnostics;
  List<CodegenDiagnostic> get diagnostics => _diagnostics ?? [diagnostic];

  @override
  String toString() => diagnostic.message;
}

/// Registry for named source-generation targets.
class TargetRegistry {
  TargetRegistry([Map<String, Target>? entries])
    : _entries = entries ?? <String, Target>{};

  final Map<String, Target> _entries;

  Iterable<String> get names => List.unmodifiable(_entries.keys);
  Iterable<Target> get values => List.unmodifiable(_entries.values);

  bool contains(String name) => _entries.containsKey(name);

  void register(String name, Target target) {
    final normalized = name.trim();
    if (normalized.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Target name cannot be empty.');
    }
    if (_entries.containsKey(normalized)) {
      throw StateError(
        'A code generation target named "$normalized" is already registered.',
      );
    }
    _entries[normalized] = target;
  }

  Target resolve(String name) {
    final target = _entries[name];
    if (target == null) {
      throw CodegenException(
        CodegenDiagnostic(
          code: 'unknown_target',
          message: 'No code generation target is registered for "$name".',
        ),
      );
    }
    return target;
  }
}
