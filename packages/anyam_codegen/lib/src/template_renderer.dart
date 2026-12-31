import 'dart:io';

import 'package:mustache_template/mustache_template.dart';
import 'package:path/path.dart' as p;

import 'template_manifest.dart';

/// Renders shared repository-level Anyam template assets.
class TemplateRenderer {
  const TemplateRenderer({required this.root});

  /// Directory containing platform folders such as flutter/ and react/.
  final Directory root;

  TemplateManifest loadManifest(String templateId) {
    _validateTemplateId(templateId);
    final directory = Directory(
      p.joinAll([root.path, ...templateId.split('/')]),
    );
    final manifestFile = File(p.join(directory.path, 'template.json'));
    if (!manifestFile.existsSync()) {
      throw FileSystemException(
        'Template manifest was not found.',
        manifestFile.path,
      );
    }
    final manifest = TemplateManifest.fromFile(manifestFile);
    if (manifest.id != templateId) {
      throw FormatException(
        'Template manifest id "${manifest.id}" does not match "$templateId".',
      );
    }
    if (manifest.engine != 'mustache') {
      throw UnsupportedError(
        'Template engine "${manifest.engine}" is not supported.',
      );
    }
    return manifest;
  }

  /// Renders all .tmpl files and strips that suffix from output paths.
  Map<String, String> render(
    String templateId,
    Map<String, Object?> variables,
  ) {
    final manifest = loadManifest(templateId);
    manifest.validateVariables(variables);
    final directory = Directory(
      p.joinAll([root.path, ...templateId.split('/')]),
    );
    if (!directory.existsSync()) {
      throw ArgumentError.value(
        templateId,
        'templateId',
        'Template directory does not exist under ${root.path}.',
      );
    }

    final files = <String, String>{};
    final entities = directory.listSync(recursive: true, followLinks: false)
      ..sort((a, b) => a.path.compareTo(b.path));
    for (final entity in entities) {
      if (entity is! File || !entity.path.endsWith('.tmpl')) continue;
      final relative = p.relative(entity.path, from: directory.path);
      if (p.isAbsolute(relative) ||
          p.split(relative).any((part) => part == '..')) {
        throw StateError('Template file escaped its template directory.');
      }
      final outputPath = relative.substring(
        0,
        relative.length - '.tmpl'.length,
      );
      if (files.containsKey(outputPath)) {
        throw StateError('Duplicate generated template path: $outputPath');
      }
      files[outputPath] = Template(
        entity.readAsStringSync(),
        htmlEscapeValues: false,
      ).renderString(variables);
    }
    if (files.isEmpty) {
      throw StateError('Template "$templateId" contains no .tmpl files.');
    }
    return files;
  }

  static void _validateTemplateId(String templateId) {
    if (!RegExp(
      r'^[a-z][a-z0-9_-]*(/[a-z][a-z0-9_-]*)+$',
    ).hasMatch(templateId)) {
      throw ArgumentError.value(
        templateId,
        'templateId',
        'Use a relative identifier such as flutter/basic.',
      );
    }
  }
}
