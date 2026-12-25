import 'dart:convert';

import 'package:mustache_template/mustache_template.dart';

/// Configuration for a generated Flutter application scaffold.
class FlutterAppOptions {
  const FlutterAppOptions({
    required this.name,
    this.displayName,
    this.description = 'A Flutter application generated with Anyam.',
  });

  /// Dart package name. Must follow pub package naming conventions.
  final String name;

  /// Human-readable application title. Defaults to [name] in title case.
  final String? displayName;

  /// Short project description.
  final String description;

  String get resolvedDisplayName =>
      displayName ?? name.split('_').map(_capitalize).join(' ');

  static String _capitalize(String value) =>
      value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';
}

/// Generates the source/configuration files for a conventional Flutter app.
///
/// The returned map is keyed by project-relative path. Platform runner
/// directories (Android, iOS, desktop and web) are intentionally left to
/// `flutter create`, so generated projects use the Flutter SDK's current
/// platform scaffolding rather than stale checked-in platform templates.
class FlutterAppTemplate {
  const FlutterAppTemplate();

  Map<String, String> generate(FlutterAppOptions options) {
    _validate(options);
    final displayName = options.resolvedDisplayName;
    final className = options.name
        .split('_')
        .map((part) => part.isEmpty
            ? ''
            : '${part[0].toUpperCase()}${part.substring(1)}')
        .join();

    final values = <String, Object>{
      'name': options.name,
      'className': className,
      'displayNameText': displayName,
      'displayName': jsonEncode(displayName),
      'description': jsonEncode(options.description),
    };

    return {
      for (final entry in _templates.entries)
        entry.key: Template(entry.value, htmlEscapeValues: false)
            .renderString(values),
    };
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

const Map<String, String> _templates = {
  'pubspec.yaml': '''
name: {{name}}
description: {{{description}}}
publish_to: none
version: 1.0.0+1

environment:
  sdk: ^3.4.0

dependencies:
  flutter:
    sdk: flutter

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^4.0.0

flutter:
  uses-material-design: true
''',
  'analysis_options.yaml': '''
include: package:flutter_lints/flutter.yaml

linter:
  rules:
    avoid_print: true
    prefer_const_constructors: true
''',
  'lib/main.dart': '''
import 'package:flutter/material.dart';

void main() {
  runApp(const {{className}}App());
}

class {{className}}App extends StatelessWidget {
  const {{className}}App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: {{{displayName}}},
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const {{className}}HomePage(),
    );
  }
}

class {{className}}HomePage extends StatelessWidget {
  const {{className}}HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text({{{displayName}}})),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.flutter_dash, size: 64),
              const SizedBox(height: 16),
              Text(
                {{{displayName}}},
                style: Theme.of(context).textTheme.headlineMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Text('Your Flutter application is ready to build.'),
            ],
          ),
        ),
      ),
    );
  }
}
''',
  'test/widget_test.dart': '''
import 'package:flutter_test/flutter_test.dart';
import 'package:{{name}}/main.dart';

void main() {
  testWidgets('renders the application home page', (tester) async {
    await tester.pumpWidget(const {{className}}App());

    expect(find.text({{{displayName}}}), findsNWidgets(2));
    expect(find.text('Your Flutter application is ready to build.'), findsOneWidget);
  });
}
''',
  'README.md': '''
# {{displayNameText}}

{{{description}}}

## Create platform runners

The Anyam template generates the app source and package configuration. Use
the installed Flutter SDK to create current platform runner directories:

```sh
flutter create --empty --project-name {{name}} .
flutter pub get
flutter test
flutter run
```

If you run `flutter create` after generating these files, restore the
generated `pubspec.yaml`, `lib/main.dart`, and `test/widget_test.dart`
if the Flutter CLI overwrites them.

## Generated structure

- `lib/main.dart` — Material 3 application entry point and starter screen.
- `test/widget_test.dart` — starter widget test.
- `pubspec.yaml` — minimal Flutter dependencies.
- `analysis_options.yaml` — Flutter lint configuration.
''',
  '.gitignore': '''
.dart_tool/
.packages
.pub/
build/
.flutter-plugins
.flutter-plugins-dependencies
.metadata
.idea/
.vscode/
*.iml
''',
};
