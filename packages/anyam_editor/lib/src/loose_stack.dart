import 'package:material_ui/material_ui.dart';
import 'package:anyam_core/anyam_core.dart';
import 'block_list.dart';

/// Drag the handle to move the whole stack or snap it into the script.
class LooseStack extends StatelessWidget {
  const LooseStack(this.stack, {super.key});
  final Block stack;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Draggable<Block>(
          data: stack,
          dragAnchorStrategy: pointerDragAnchorStrategy,
          feedback: Material(
            type: MaterialType.transparency,
            child: Opacity(
              opacity: 0.92,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Icon(Icons.layers, size: 28),
                  SizedBox(width: 6),
                  Icon(Icons.drag_indicator, size: 20),
                ],
              ),
            ),
          ),
          childWhenDragging: const Opacity(
            opacity: 0.4,
            child: Icon(Icons.drag_handle),
          ),
          child: const Icon(Icons.drag_handle),
        ),
        BlockList(stack.slots['body']!, parent: stack.id),
      ]);
}
