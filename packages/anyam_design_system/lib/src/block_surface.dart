import 'package:material_ui/material_ui.dart';
import 'block_layout.dart';
import 'shapes.dart';

/// Any shaped block: a header, plus an optional nested area.
class BlockSurface extends StatelessWidget {
  const BlockSurface(
      {super.key,
      required this.shape,
      required this.color,
      required this.header,
      this.child,
      this.active = false});
  final String shape;
  final int color;
  final Widget header;
  final Widget? child;
  final bool active;

  @override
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
