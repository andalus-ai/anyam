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
    const metrics = BlockLayoutMetrics.standard;
    final hasBody = widget.child != null;
    final content =
        hasBody
            ? IntrinsicWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(height: metrics.headerHeight, child: widget.header),
                  Padding(
                    padding: EdgeInsets.only(left: metrics.cavityContentInset),
                    child: widget.child,
                  ),
                  SizedBox(height: metrics.cavityBottomSpacing),
                ],
              ),
            )
            : SizedBox(height: metrics.headerHeight, child: widget.header);

    // Statement paths reserve connector depth inside their own layout bounds.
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
          padding: const EdgeInsets.only(bottom: BlockGeometry.connectorDepth),
          child: content,
        ),
      ),
    );
  }
}
