import 'package:material_ui/material_ui.dart';

/// Brand colors shared by the Anyam editor and design system.
const ink = Color(0xFF1F2A44);
const snap = Color(0xFFFFC53D);

enum BlockCategory {
  motion,
  looks,
  sound,
  events,
  control,
  sensing,
  operators,
  variables,
  myBlocks,
  extensions,
}

class BlockPalette {
  const BlockPalette._();

  static const motion = Color(0xFF4C97FF);
  static const looks = Color(0xFF9966FF);
  static const sound = Color(0xFFCF63CF);
  static const events = Color(0xFFFFBF00);
  static const control = Color(0xFFFFAB19);
  static const sensing = Color(0xFF5CB1D6);
  static const operators = Color(0xFF59C059);
  static const variables = Color(0xFFFF8C1A);
  static const myBlocks = Color(0xFFFF6680);
  static const extensions = Color(0xFF64748B);

  static const Map<BlockCategory, Color> colors = {
    BlockCategory.motion: motion,
    BlockCategory.looks: looks,
    BlockCategory.sound: sound,
    BlockCategory.events: events,
    BlockCategory.control: control,
    BlockCategory.sensing: sensing,
    BlockCategory.operators: operators,
    BlockCategory.variables: variables,
    BlockCategory.myBlocks: myBlocks,
    BlockCategory.extensions: extensions,
  };

  static Color colorFor(BlockCategory category) => colors[category]!;
}

/// Shared dimensions for block silhouettes, sockets, and nested statements.
class BlockGeometry {
  const BlockGeometry._();

  static const headerHeight = 48.0;
  static const connectorWidth = 18.0;
  static const connectorDepth = 5.0;
  static const cavityIndent = 22.0;
  static const cavityHeaderHeight = 48.0;
  static const cavityBottomPadding = 16.0;
  static const socketGap = 6.0;
  static const socketDropBorderWidth = 3.0;
  static const selectionStrokeWidth = 4.0;
  static const booleanPointInset = 12.0;
  static const reporterRadiusFactor = 0.5;
  static const minimumBlockWidth = 160.0;
  static const dropGapHeight = 8.0;
  static const activeDropGapHeight = 32.0;

  /// Full hit area for an insertion point; the visible marker stays smaller.
  static const snapTargetExtent = 16.0;
  static const snapIndicatorHeight = 4.0;
  static const activeSnapIndicatorHeight = 12.0;

  /// Extra hit area around value sockets.
  static const socketHitSlop = 8.0;

  /// Free-canvas alignment grid and the distance required to engage it.
  static const canvasGridSize = 16.0;
  static const canvasSnapThreshold = 6.0;
}

class BlockInteraction {
  const BlockInteraction._();

  static const selected = snap;
  static const dropTarget = snap;
  static const dropTargetFill = Color(0x66FFC53D);
  static const invalidDrop = Color(0xFFE05A5A);
  static const invalidDropFill = Color(0x33E05A5A);
  static const disabledOpacity = 0.4;
  static const hoverOpacity = 0.10;
}

final anyamLightTheme = ThemeData(
  colorSchemeSeed: ink,
  brightness: Brightness.light,
  scaffoldBackgroundColor: const Color(0xFFEEF0E6),
);

final anyamDarkTheme = ThemeData(
  colorSchemeSeed: ink,
  brightness: Brightness.dark,
  scaffoldBackgroundColor: const Color(0xFF171C2A),
);

/// Backwards-compatible default theme.
final anyamTheme = anyamLightTheme;
