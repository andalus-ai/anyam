# anyam_design_system

Shared visual primitives and assets for the Anyam block editor.

## Features

- Theme tokens and block surface painting.
- Shared block input and weave primitives.
- A renderer-agnostic SVG asset library for block silhouettes and glyphs.
- `BlockAssetCatalog` for stable built-in block and shape asset lookup.
- `BlockIcon` for rendering built-in SVG glyphs with runtime color and size.

## SVG assets

The source assets live in `assets/blocks/`:

- `shapes/`: stack, cavity, reporter, and boolean silhouettes.
- `icons/`: glyphs for built-in Motion, Control, Looks, Math, Variables, and Pen blocks.
- `manifest.json`: stable block IDs, shape IDs, colors, and asset paths.

Use the public catalog rather than duplicating asset paths:

```dart
BlockIcon(blockType: 'move', color: Colors.white, size: 18);

final iconPath = BlockAssetCatalog.iconFor('move');
final shapePath = BlockAssetCatalog.shapeFor('cavity');
```

Unknown block IDs return `null`, allowing extensions to supply their own presentation
without making the design system depend on extension packages.

## Rendering boundary

SVG glyphs are rendered with `flutter_svg`. Shape silhouettes are provided as SVG
assets for shared tooling and preview surfaces; the editor continues to use its
size-aware `BlockPainter` paths for live block geometry. This is intentional:
nested statement cavities and connector notches must adapt to content size rather
than stretching a fixed SVG viewport. The painter remains the source of truth for
interactive geometry until a measured, path-based SVG layout model is introduced.

SVG assets are presentation-only. Block semantics, sockets, compilation, and
extension registration remain owned by their respective packages.
