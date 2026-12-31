import 'dart:convert';
import 'dart:io';

import 'template_renderer.dart';

/// Options for the Flutter basic application template.
class FlutterAppOptions {
  const FlutterAppOptions({
    required this.name,
    this.displayName,
    this.description = 'A Flutter application generated with Anyam.',
  });

  final String name;
  final String? displayName;
  final String description;

  String get resolvedDisplayName =>
      displayName ?? name.split('_').map(_capitalize).join(' ');

  static String _capitalize(String value) =>
      value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';
}

/// Facade for the `flutter/basic` repository template.
///
/// [templateRoot] must point to the repository's `templates/` directory.
class FlutterAppTemplate {
  const FlutterAppTemplate({required this.templateRoot});

  final Directory templateRoot;

  Map<String, String> generate(FlutterAppOptions options) {
    _validate(options);
    final className =
        options.name
            .split('_')
            .map(
              (part) =>
                  part.isEmpty
                      ? ''
                      : '${part[0].toUpperCase()}${part.substring(1)}',
            )
            .join();

    return TemplateRenderer(root: templateRoot).render('flutter/basic', {
      'name': options.name,
      'className': className,
      'displayNameText': options.resolvedDisplayName,
      'displayName': jsonEncode(options.resolvedDisplayName),
      'description': options.description,
      'descriptionYaml': jsonEncode(options.description),
    });
  }

  void _validate(FlutterAppOptions options) {
    if (!RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(options.name)) {
      throw ArgumentError.value(
        options.name,
        'name',
        'Must be a valid Dart package name: lowercase letters, digits, '
            'and underscores, starting with a lowercase letter.',
      );
    }
    if (options.description.trim().isEmpty) {
      throw ArgumentError.value(
        options.description,
        'description',
        'Must not be empty.',
      );
    }
    if (options.displayName != null && options.displayName!.trim().isEmpty) {
      throw ArgumentError.value(
        options.displayName,
        'displayName',
        'Must not be empty when supplied.',
      );
    }
  }
}
