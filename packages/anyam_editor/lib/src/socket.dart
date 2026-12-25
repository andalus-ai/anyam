import 'package:material_ui/material_ui.dart';
import 'package:anyam_core/anyam_core.dart';
import 'package:anyam_design_system/anyam_design_system.dart';

/// An input hole that only accepts one kind of value block.
class Socket extends StatelessWidget {
  const Socket(
      {super.key,
      required this.accepts,
      required this.onDrop,
      required this.child});
  final bool Function(Block) accepts;
  final ValueChanged<Block> onDrop;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const metrics = BlockLayoutMetrics.standard;
    return DragTarget<Block>(
      onWillAcceptWithDetails: (d) => accepts(d.data),
      onAcceptWithDetails: (d) => onDrop(d.data),
      builder: (_, over, __) => Container(
        margin: EdgeInsets.only(right: metrics.socketGap),
        padding: EdgeInsets.all(metrics.socketHitSlop),
        foregroundDecoration: over.isEmpty
            ? null
            : BoxDecoration(border: Border.all(color: snap, width: 3)),
        child: child,
      ),
    );
  }
}
