# anyam_codegen

Code generation utilities for Anyam. The package currently supports exporting
Anyam IR to Dart, Python, and JavaScript, and provides a project template for
bootstrapping Flutter applications.

## Flutter application template

`FlutterAppTemplate` returns a map of project-relative file paths to contents.
It creates a minimal Material 3 app source scaffold with a package manifest,
lint configuration, starter widget test, README, and ignore rules.

```dart
import 'package:anyam_codegen/anyam_codegen.dart';

void main() {
  const template = FlutterAppTemplate();
  final files = template.generate(
    const FlutterAppOptions(
      name: 'inventory_mobile',
      displayName: 'Inventory Mobile',
      description: 'A mobile inventory application.',
    ),
  );

  // Write each entry to its project-relative path using your host's
  // filesystem or project-export implementation.
  print(files.keys);
}
```

The template deliberately delegates Android, iOS, web, and desktop runner
generation to the installed Flutter SDK. After writing the files, run
`flutter create --empty --project-name <package_name> .`, then restore the
generated source files if the CLI overwrote them, followed by `flutter pub get`.

## Current boundaries

This is a project scaffold, not yet an IR-to-Flutter widget compiler. Anyam's
existing IR remains the source for supported language exports. A future
Flutter UI generation target should be introduced only after the language
model defines UI constructs and their validation semantics.
