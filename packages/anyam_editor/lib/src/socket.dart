import 'package:material_ui/material_ui.dart';
import 'package:anyam_core/anyam_core.dart';
import 'package:anyam_design_system/anyam_design_system.dart';

/// An input hole that only accepts one kind of value block.
class Socket extends StatelessWidget {
  const Socket({
    super.key,
    required this.accepts,
    required this.onDrop,
    required this.child,
  });

  final bool Function(Block) accepts;
  final ValueChanged<Block> onDrop;
  final Widget child;

  @override
  Widget build(BuildContext context) => DragTarget<Block>(
    onWillAcceptWithDetails: (details) => accepts(details.data),
    onAcceptWithDetails: (details) => onDrop(details.data),
    builder:
        (_, candidates, rejected) => Container(
          margin: const EdgeInsets.only(right: BlockGeometry.socketGap),
          padding: const EdgeInsets.all(BlockGeometry.socketHitSlop),
          foregroundDecoration:
              candidates.isEmpty && rejected.isEmpty
                  ? null
                  : BoxDecoration(
                    border: Border.all(
                      color:
                          candidates.isNotEmpty
                              ? BlockInteraction.dropTarget
                              : BlockInteraction.invalidDrop,
                      width: BlockGeometry.socketDropBorderWidth,
                    ),
                    borderRadius: BorderRadius.circular(4),
                  ),
          child: child,
        ),
  );
}
