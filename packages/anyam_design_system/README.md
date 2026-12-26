# Anyam block design system

Presentation primitives for the Anyam visual programming editor.

## Shape registry

```dart
import 'package:anyam_design_system/anyam_design_system.dart';

final shape = shapeRegistry['reporter'];
final path = shape.buildPath(const Size(120, 48));
```

The built-in registry contains four stable shape IDs:

| ID | Kind | Intended use |
| --- | --- | --- |
| `stack` | `statement` | Statement blocks joined vertically |
| `cavity` | `statementContainer` | Control blocks with nested statement bodies |
| `reporter` | `reporter` | Value-producing blocks |
| `boolean` | `boolean` | Boolean condition blocks |

Register additional shapes by creating a `BlockShape` and passing it to
`ShapeRegistry.register`. Duplicate or empty IDs are rejected. Geometry is
presentation-only: connector compatibility and compiler semantics remain in
`anyam_core`.

The legacy `shapes` map remains exported for existing integrations. New code
should use `shapeRegistry` so it can inspect shape metadata as well as build
paths.

## Theme and geometry

Use `BlockPalette` for consistent category colors, `BlockGeometry` for
shared connector/socket/surface dimensions, and `BlockInteraction` for
selection and drop-target styling. These are presentation tokens and do not
change block definitions or language semantics.

The package exports `anyamLightTheme` and `anyamDarkTheme`; `anyamTheme`
remains an alias for the light theme for backwards compatibility.

SVG source assets live in `assets/blocks/shapes`; block glyphs live in
`assets/blocks/icons`. Keep asset IDs aligned with registry IDs.
