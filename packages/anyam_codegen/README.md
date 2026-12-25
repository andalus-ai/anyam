# anyam_codegen

Code generation utilities for Anyam. The package exports source generators
for Anyam IR and a reusable renderer for repository-level project templates.

## Template assets

Project templates live in the repository's top-level `templates/` directory,
not as embedded strings in this package. The layout is platform-first:

- `templates/flutter/<template-id>/`
- `templates/react/<template-id>/`
- `templates/html_canvas/<template-id>/`

Each template contains a `template.json` manifest and Mustache source files
ending in `.tmpl`. Rendering removes the suffix to produce the project path.

## Rendering a template

```dart
import 'dart:io';

import 'package:anyam_codegen/anyam_codegen.dart';

void main() {
  final renderer = TemplateRenderer(root: Directory('templates'));
  final files = renderer.render('flutter/basic', {
    'name': 'inventory_mobile',
    'className': 'InventoryMobile',
    'displayName': '"Inventory Mobile"',
    'displayNameText': 'Inventory Mobile',
    'description': 'A mobile inventory application.',
    'descriptionYaml': '"A mobile inventory application."',
  });

  print(files.keys);
}
```

The root is explicit because templates are repository assets rather than
package resources. Applications should resolve the repository/templates path
from their workspace or configuration and pass it to the renderer.

`FlutterAppTemplate` is a convenience facade for `flutter/basic` and takes
the same explicit template root. Platform runner directories are generated
by the installed Flutter SDK, avoiding stale checked-in native projects.

## Boundaries

The template renderer creates project files; it is separate from Anyam IR
code generation. The Flutter starter is a project scaffold, not yet an
IR-to-Flutter widget compiler.
