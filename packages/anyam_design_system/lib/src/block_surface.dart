import 'package:material_ui/material_ui.dart';
import 'shapes.dart';
import 'tokens.dart';

/// Any shaped block: a header, plus an optional nested area.
class BlockSurface extends StatelessWidget {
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
  Widget build(BuildContext context) => CustomPaint(
        painter: BlockPainter(shape, color, active),
        child: child == null
            ? SizedBox(height: BlockGeometry.headerHeight, child: header)
            : IntrinsicWidth(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: BlockGeometry.headerHeight, child: header),
                    Padding(
                      padding: const EdgeInsets.only(
                        left: BlockGeometry.cavityIndent,
                      ),
                      child: child,
                    ),
                    const SizedBox(
                      height: BlockGeometry.cavityBottomPadding,
                    ),
                  ],
                ),
              ),
      );
}
