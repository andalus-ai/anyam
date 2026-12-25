/// Shared measurements for block presentation and layout.
///
/// These values are presentation contracts, not language or connector
/// semantics. Keep painters and widgets on the same metrics to avoid visual
/// seams between block outlines and their content.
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
  });

  /// Canonical dimensions used by built-in block shapes and [BlockSurface].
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
}
