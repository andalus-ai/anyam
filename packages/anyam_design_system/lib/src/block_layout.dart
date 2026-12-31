import 'package:material_ui/material_ui.dart';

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

/// Interaction regions derived from shared metrics and, optionally, the exact
/// outline path used to paint the block. Coordinates are block-local.
class BlockLayoutGeometry {
  const BlockLayoutGeometry({
    required this.size,
    this.hasCavity = false,
    this.metrics = BlockLayoutMetrics.standard,
  });

  final Size size;
  final bool hasCavity;
  final BlockLayoutMetrics metrics;

  Rect get bounds => Offset.zero & size;

  Rect get headerRect => Rect.fromLTWH(
    0,
    0,
    size.width,
    size.height < metrics.headerHeight ? size.height : metrics.headerHeight,
  );

  Rect get cavityRect {
    if (!hasCavity) return Rect.zero;
    final left = metrics.cavityContentInset.clamp(0.0, size.width);
    final top = metrics.headerHeight.clamp(0.0, size.height);
    final bottom = (size.height - metrics.cavityBottomSpacing).clamp(
      top,
      size.height,
    );
    return Rect.fromLTRB(
      left,
      top,
      size.width < left ? left : size.width,
      bottom,
    );
  }

  Offset get cavityContentOrigin =>
      Offset(metrics.cavityContentInset, metrics.headerHeight);

  Rect expandSocketHitRect(Rect visualRect) =>
      visualRect.inflate(metrics.socketHitSlop);

  /// If [outline] is supplied, points in transparent corners and cut-outs are
  /// classified as outside even when they fall inside the rectangular bounds.
  BlockHitRegion hitTest(Offset position, {Path? outline}) {
    if (!bounds.contains(position) ||
        (outline != null && !outline.contains(position))) {
      return BlockHitRegion.outside;
    }
    if (hasCavity && cavityRect.contains(position))
      return BlockHitRegion.cavity;
    if (headerRect.contains(position)) return BlockHitRegion.header;
    return BlockHitRegion.outside;
  }
}
