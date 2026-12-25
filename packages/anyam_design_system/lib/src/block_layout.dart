import 'package:material_ui/material_ui.dart';

/// Shared measurements for block presentation and layout.
///
/// These values are presentation contracts, not language or connector
/// semantics. Keep painters, widgets, and interaction targets on the same
/// metrics to avoid visual seams between block outlines and their content.
class BlockLayoutMetrics {
  const BlockLayoutMetrics({
    this.headerHeight = 48,
    this.cavityContentInset = 22,
    this.cavityBottomSpacing = 16,
    this.notchDepth = 5,
    this.topNotchStart = 16,
    this.topNotchOuter = 20,
    this.topNotchInner = 34,
    this.topNotchEnd = 38,
    this.cavityNotchStart = 58,
    this.cavityNotchOuter = 54,
    this.cavityNotchInner = 40,
    this.cavityNotchEnd = 36,
    this.socketHitSlop = 4,
    this.socketGap = 6,
    this.stackGap = 7,
    this.dropTargetHeight = 24,
    this.activeDropTargetHeight = 32,
  });

  static const standard = BlockLayoutMetrics();

  final double headerHeight;
  final double cavityContentInset;
  final double cavityBottomSpacing;
  final double notchDepth;
  final double topNotchStart;
  final double topNotchOuter;
  final double topNotchInner;
  final double topNotchEnd;
  final double cavityNotchStart;
  final double cavityNotchOuter;
  final double cavityNotchInner;
  final double cavityNotchEnd;
  final double socketHitSlop;
  final double socketGap;
  final double stackGap;
  final double dropTargetHeight;
  final double activeDropTargetHeight;
}

enum BlockHitRegion { outside, header, cavity }

/// Rectangular interaction regions derived from the same metrics as layout.
/// Coordinates are local to the block's top-left corner.
class BlockLayoutGeometry {
  const BlockLayoutGeometry({
    required this.size,
    this.hasCavity = false,
    this.metrics = BlockLayoutMetrics.standard,
  });

  final Size size;
  final bool hasCavity;
  final BlockLayoutMetrics metrics;

  Rect get headerRect => Rect.fromLTWH(
        0, 0, size.width,
        size.height < metrics.headerHeight ? size.height : metrics.headerHeight,
      );

  Rect get cavityRect => hasCavity
      ? Rect.fromLTWH(
          metrics.cavityContentInset,
          metrics.headerHeight,
          size.width - metrics.cavityContentInset,
          size.height - metrics.headerHeight - metrics.cavityBottomSpacing,
        )
      : Rect.zero;

  Offset get cavityContentOrigin =>
      Offset(metrics.cavityContentInset, metrics.headerHeight);

  Rect expandSocketHitRect(Rect visualRect) => visualRect.inflate(metrics.socketHitSlop);

  BlockHitRegion hitTest(Offset position) {
    if (!Rect.fromLTWH(0, 0, size.width, size.height).contains(position)) {
      return BlockHitRegion.outside;
    }
    if (hasCavity && cavityRect.contains(position)) return BlockHitRegion.cavity;
    if (headerRect.contains(position)) return BlockHitRegion.header;
    return BlockHitRegion.outside;
  }
}
