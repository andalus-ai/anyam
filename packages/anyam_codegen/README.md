# anyam_codegen

Code generation utilities for Anyam. The package exports IR-to-source
generators and a reusable renderer for repository-level project templates.

## Flutter project generation

The complete Flutter workflow is implemented by `FlutterProjectGenerator`.
It validates inputs, loads the template manifest, renders files, asks the
installed Flutter SDK to create platform runners, writes generated source,
formats it, resolves dependencies, and runs analysis and tests.

~~~dart
import 'dart:io';

import 'package:anyam_codegen/anyam_codegen.dart';

Future<void> main() async {
  final generator = FlutterProjectGenerator(
    templateRoot: Directory('templates'),
  );

  final result = await generator.generate(
    FlutterProjectOptions(
      app: const FlutterAppOptions(
        name: 'inventory_mobile',
        displayName: 'Inventory Mobile',
        description: 'A mobile inventory application.',
      ),
      destination: Directory('build/inventory_mobile'),
    ),
  );

  print(result.directory.path);
}
~~~

The destination must not exist. Generation happens in a staging directory;
a failure cleans up staging files instead of leaving a partial project.
Flutter must be installed and available on `PATH`.

## Template assets

Project templates live in the repository's top-level `templates/` directory:

- `templates/flutter/<template-id>/`
- `templates/react/<template-id>/`
- `templates/html_canvas/<template-id>/`

Each template contains a `template.json` manifest and Mustache source files
ending in `.tmpl`. Rendering removes the suffix to produce the project path.
The manifest is the source of truth for required template variables.

## Lower-level APIs

Use `TemplateRenderer` to render any manifest-backed Mustache template into
a map of relative paths and contents. `FlutterAppTemplate` is a convenience
facade for `flutter/basic` when the Flutter SDK should not be invoked.

## Boundaries

The template renderer creates project files; it is separate from Anyam IR
code generation. The Flutter starter is a project scaffold, not yet an
IR-to-Flutter widget compiler.

## IR target feature support

Targets can opt into whole-program feature validation by passing
`supportedFeatures` to `Target`. Generation checks statements, nested bodies,
expressions, and event handlers before rendering. Unsupported constructs are
reported together through `CodegenException.diagnostics`, with each diagnostic
retaining its originating block ID.

Leaving `supportedFeatures` null preserves unchecked behavior for existing
custom targets. Extension operations must provide a template for the selected
language.

## Registering custom operations

A custom IR statement uses `Custom(blockId, operationName, arguments)`.
Pass the operation definitions to `generate` or `generateMapped` as the
optional third argument. The map key must match `Custom.op`; each `Op`
contains the runtime implementation and a map of target-language Mustache
templates. Template variables correspond to the named IR arguments.

~~~dart
final operations = <String, Op>{
  'pulse': Op(
    (turtle, args) {
      // Runtime behavior for the interpreter.
      turtle.say('pulse ${args['count']}');
    },
    {
      'Python': 'print("pulse {{count}}")',
      'JavaScript': 'console.log("pulse {{count}}");',
    },
  ),
};

final program = Program([
  Custom('pulse-block-1', 'pulse', {'count': NumLit(3)}),
]);

final python = generate(program, 'Python', operations);
~~~

Register a template for every target that should support the operation.
Generation fails with an `unsupported_operation` diagnostic when the operation
is unknown or has no template for the selected language. The diagnostic keeps
the custom statement's `blockId`, which also appears in the source map from
`generateMapped`. Runtime behavior and code-generation templates are separate:
a target template does not make an operation executable by the interpreter.

The operation map is supplied by the host alongside the program; extensions
should contribute their `Op` definitions during the host's explicit compiled
extension-registration step. Anyam does not load or execute downloaded Dart
code as an extension.
