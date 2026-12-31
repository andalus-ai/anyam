import 'dart:io';

import 'package:anyam_codegen/anyam_codegen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final template = FlutterAppTemplate(
    templateRoot: Directory('../../templates'),
  );

  test('generates a Flutter application from repository template assets', () {
    final files = template.generate(
      const FlutterAppOptions(
        name: 'inventory_mobile',
        displayName: 'Inventory Mobile',
        description: 'A mobile inventory application.',
      ),
    );

    expect(
      files.keys,
      containsAll([
        'pubspec.yaml',
        'analysis_options.yaml',
        'lib/main.dart',
        'test/widget_test.dart',
        'README.md',
        '.gitignore',
      ]),
    );
    expect(files['pubspec.yaml'], contains('name: inventory_mobile'));
    expect(
      files['pubspec.yaml'],
      contains('description: "A mobile inventory application."'),
    );
    expect(files['lib/main.dart'], contains('class InventoryMobileApp'));
    expect(files['lib/main.dart'], contains('Inventory Mobile'));
    expect(
      files['test/widget_test.dart'],
      contains('inventory_mobile/main.dart'),
    );
    expect(files['README.md'], contains('A mobile inventory application.'));
    expect(
      files['README.md'],
      isNot(contains('"A mobile inventory application."')),
    );
  });

  test('derives a readable display name from the package name', () {
    final files = template.generate(
      const FlutterAppOptions(name: 'field_service_app'),
    );

    expect(files['lib/main.dart'], contains('Field Service App'));
  });

  test('rejects invalid Dart package names', () {
    expect(
      () => template.generate(const FlutterAppOptions(name: 'Inventory-App')),
      throwsArgumentError,
    );
  });

  test('rejects an empty description', () {
    expect(
      () => template.generate(
        const FlutterAppOptions(name: 'inventory_app', description: '  '),
      ),
      throwsArgumentError,
    );
  });

  test('rejects an empty display name', () {
    expect(
      () => template.generate(
        const FlutterAppOptions(name: 'inventory_app', displayName: '  '),
      ),
      throwsArgumentError,
    );
  });
}
