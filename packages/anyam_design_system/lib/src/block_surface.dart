import 'package:material_ui/material_ui.dart';
import 'block_layout.dart';
import 'shapes.dart';
import 'tokens.dart';

/// A responsive block silhouette with optional nested statement content.
class BlockSurface extends StatefulWidget {
  const BlockSurface({
    super.key,
    required this.shape,
    required this.color,
    required this.header,
    this.child,
    this.active = false,
  });

  final String shape;
  final int color;
  final Widget header;
  final Widget? child;
  final bool active;

  @override
  State<BlockSurface> createState() => _BlockSurfaceState();
}

class _BlockSurfaceState extends State<BlockSurface> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final hasBody = widget.child != null;
    final content = hasBody
        ? IntrinsicWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: BlockGeometry.headerHeight,
                  child: widget.header,
                ),
                Padding(
                  padding: const EdgeInsets.only(
                    left: BlockGeometry.cavityIndent,
                  ),
                  child: widget.child,
                ),
                const SizedBox(height: BlockGeometry.cavityBottomPadding),
              ],
            ),
          )
        : SizedBox(
            height: BlockGeometry.headerHeight,
            child: widget.header,
          );

    // Statement paths include their bottom connector within this reserved
    // space. This prevents connector clipping in lists and nested cavities.
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: CustomPaint(
        painter: BlockPainter(
          widget.shape,
          widget.color,
          widget.active,
          hovered: _hovered,
        ),
        child: Padding(
          padding: const EdgeInsets.only(
            bottom: BlockGeometry.connectorDepth,
          ),
          child: content,
        ),
      ),
  Widget build(BuildContext context) {
    const metrics = BlockLayoutMetrics.standard;
    return CustomPaint(
      painter: BlockPainter(shape, color, active),
      child: child == null
          ? SizedBox(height: metrics.headerHeight, child: header)
          : IntrinsicWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(height: metrics.headerHeight, child: header),
                  Padding(
                    padding: EdgeInsets.only(
                      left: metrics.cavityContentInset,
                    ),
                    child: child,
                  ),
                  SizedBox(height: metrics.cavityBottomSpacing),
                ],
              ),
            ),
    );
  }
}
