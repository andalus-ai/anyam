import 'dart:io';

import 'package:mustache_template/mustache_template.dart';

/// Renders shared repository-level Anyam template assets.
class TemplateRenderer {
  const TemplateRenderer({required this.root});

  /// Directory containing platform folders such as `flutter/` and `react/`.
  final Directory root;

  /// Renders `<templateId>/**/*.tmpl` and strips the final `.tmpl`
  /// extension from each generated relative path.
  Map<String, String> render(
    String templateId,
    Map<String, Object?> variables,
  ) {
    if (!RegExp(r'^[a-z][a-z0-9_-]*(/[a-z][a-z0-9_-]*)+$')
        .hasMatch(templateId)) {
      throw ArgumentError.value(templateId, 'templateId',
          'Use a relative identifier such as flutter/basic.');
    }
    final directory = Directory(
      '${root.path}${Platform.pathSeparator}'
      '${templateId.split('/').join(Platform.pathSeparator)}',
    );
    if (!directory.existsSync()) {
      throw ArgumentError.value(templateId, 'templateId',
          'Template directory does not exist under ${root.path}.');
    }

    final files = <String, String>{};
    for (final entity in directory.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.tmpl')) continue;
      final prefix = directory.path.endsWith(Platform.pathSeparator)
          ? directory.path
          : '${directory.path}${Platform.pathSeparator}';
      if (!entity.path.startsWith(prefix)) {
        throw StateError('Template file escaped its template directory.');
      }
      final relative = entity.path.substring(prefix.length);
      final outputPath =
          relative.substring(0, relative.length - '.tmpl'.length);
      files[outputPath] = Template(
        entity.readAsStringSync(),
        htmlEscapeValues: false,
      ).renderString(variables);
    }
    return files;
  }
}
