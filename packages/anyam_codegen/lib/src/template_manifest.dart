import 'dart:convert';
import 'dart:io';

/// Metadata and input contract for a repository-level project template.
class TemplateManifest {
  const TemplateManifest({
    required this.id,
    required this.name,
    required this.description,
    required this.version,
    required this.engine,
    required this.variables,
  });

  final String id;
  final String name;
  final String description;
  final String version;
  final String engine;
  final Map<String, TemplateVariable> variables;

  factory TemplateManifest.fromFile(File file) {
    final decoded = jsonDecode(file.readAsStringSync());
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Template manifest must be a JSON object.');
    }
    final rawVariables = decoded['variables'];
    if (rawVariables is! Map<String, dynamic>) {
      throw const FormatException(
        'Template manifest must declare a variables object.',
      );
    }
    final variables = <String, TemplateVariable>{};
    for (final entry in rawVariables.entries) {
      final value = entry.value;
      if (value is! Map<String, dynamic>) {
        throw FormatException('Variable "${entry.key}" must be an object.');
      }
      variables[entry.key] = TemplateVariable(
        type: value['type'] as String? ?? 'string',
        required: value['required'] as bool? ?? false,
      );
    }
    return TemplateManifest(
      id: _requiredString(decoded, 'id'),
      name: _requiredString(decoded, 'name'),
      description: _requiredString(decoded, 'description'),
      version: _requiredString(decoded, 'version'),
      engine: _requiredString(decoded, 'engine'),
      variables: variables,
    );
  }

  static String _requiredString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Template manifest field "$key" must be a string.');
    }
    return value;
  }

  void validateVariables(Map<String, Object?> values) {
    final missing =
        variables.entries
            .where(
              (entry) =>
                  entry.value.required &&
                  (!values.containsKey(entry.key) || values[entry.key] == null),
            )
            .map((entry) => entry.key)
            .toList()
          ..sort();
    if (missing.isNotEmpty) {
      throw ArgumentError(
        'Template "$id" is missing required variables: ${missing.join(', ')}.',
      );
    }
    for (final entry in variables.entries) {
      if (entry.value.type == 'string' &&
          values[entry.key] != null &&
          values[entry.key] is! String) {
        throw ArgumentError.value(
          values[entry.key],
          entry.key,
          'Template variable must be a string.',
        );
      }
    }
  }
}

class TemplateVariable {
  const TemplateVariable({required this.type, required this.required});

  final String type;
  final bool required;
}
