# Anyam block assets

This directory contains presentation-only SVG assets for the Anyam block editor.

## Structure

- `shapes/`: scalable silhouettes for the four shape families currently used by `BlockDef.shape`.
- `icons/`: small glyphs for the currently registered built-in block types.

## Conventions

- SVGs use a fixed `viewBox`, no embedded raster data, and no external resources.
- Shape files use `currentColor` for fill. Set the SVG color to the registered block color.
- Icon files use `currentColor` for stroke. Set the SVG color to a high-contrast foreground (normally white on current block fills).
- Filenames are stable IDs: shape filenames match shape IDs; icon filenames match block type IDs.
- These assets do not define block semantics, connectors, input positions, or compiler behavior. Those remain owned by `anyam_core` and the editor's shape/connector model.
- Extensions may add icons under `icons/` and register their asset path through a future extension presentation manifest. Do not make core depend on a specific extension.

## Current shape families

| Shape ID | SVG | Meaning |
| --- | --- | --- |
| `stack` | `shapes/stack.svg` | Statement block with top/bottom statement connectors |
| `cavity` | `shapes/cavity.svg` | Control block with a nested statement cavity |
| `reporter` | `shapes/reporter.svg` | Rounded value block |
| `boolean` | `shapes/boolean.svg` | Boolean/condition block |

## Current block icons

`move`, `turn`, `square`, `repeat`, `if`, `say`, `compare`, `math`, `set`, `change`, `penup`, and `pendown`.

The SVG files are deliberately renderer-agnostic. A Flutter renderer can consume them with an SVG package, while other clients can load them directly.
