# Flutter project generation

Anyam keeps project-generation assets in the repository-level `templates/`
directory. The first complete project template is `flutter/basic`.

## Complete generation lifecycle

`FlutterProjectGenerator` turns a template into a complete Flutter project:

1. Validate project options and selected Flutter platforms.
2. Read `templates/flutter/basic/template.json` and validate required inputs.
3. Render all Mustache files from the template.
4. Create a staging directory beside the requested destination.
5. Run the installed Flutter SDK to scaffold platform runner directories.
6. Write rendered project files over the SDK's starter Dart/configuration files.
7. Run Dart formatting, dependency resolution, static analysis, and tests.
8. Rename the staging directory to the requested destination.

The destination must not already exist. A failed generation removes its staging
directory and leaves the destination untouched. Flutter must be installed and
available on `PATH`.

## Usage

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
      platforms: const {'android', 'ios', 'web'},
    ),
  );

  print('Generated ${result.directory.path}');
  print('Wrote ${result.generatedFiles} template files');
  print('Commands: ${result.commands.join(', ')}');
}
~~~

The default platforms are Android, iOS, and web. Supported values are
`android`, `ios`, `web`, `linux`, `macos`, and `windows`. Set
`runAnalyze: false` or `runTests: false` to skip those verification steps.
Formatting and `flutter pub get` always run.

## Lower-level rendering

For tools that need generated source without invoking the Flutter SDK, use
`TemplateRenderer` or `FlutterAppTemplate` directly. These return a map of
relative file paths to contents and do not write to disk.

## Template contract

Each template directory contains a `template.json` manifest describing its
identifier, display metadata, rendering engine, and variables. Mustache source
files end in `.tmpl`; the renderer strips that suffix when producing output
paths. Required variables are checked against the manifest before rendering.

## Scope

This workflow scaffolds a Flutter project from template assets. IR compilation
is a separate code-generation stage: `generate(program, 'Flutter')` emits a
runnable Flutter app with a turtle drawing runtime. Generated Flutter programs expose `AnyamRuntime`, `AnyamTraceEvent`, and
`AnyamExecutionController`. The generated app provides Run, Pause, Resume,
Step, and Reset controls. Each executed source statement records its originating
workspace `blockId`, and the app highlights the current trace entry alongside
the drawing. A live Variables panel shows current values, while each assignment
is recorded with its source block ID and execution step. Condition evaluations
show the expression and true/false result; repeat loops expose the current
iteration and total count. These events are also associated with source blocks
and execution steps. Execution yields between
steps so the UI can process controls.

The generated runtime also captures immutable inspection snapshots after variable
updates, condition decisions, repeat iterations, and turtle movement/turning.
The Timeline controls navigate previous and next snapshots and return to Live.
While inspecting a historical snapshot, the Variables panel, trace history,
condition/loop records, and turtle drawing are rendered from that snapshot.
Timeline navigation is disabled while execution is active. This is inspection
only: selecting a historical snapshot does not rewind the interpreter or make
the program resumable from that point. Reset clears the snapshot history.
Reset requests cooperative cancellation at the next statement boundary and
clears the drawing, trace, variable values, variable-change history, condition history, and loop history. The generated controller also enforces a 5,000-step
limit and reports runtime exceptions or step-limit failures with the current
source block ID and executed-step count. Failures remain visible in the generated
app until reset or a new run.

The Python, JavaScript, and Dart generators remain source-code backends.
