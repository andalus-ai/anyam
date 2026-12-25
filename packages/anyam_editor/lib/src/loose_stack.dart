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
          feedback: const Icon(Icons.layers, size: 32),
          child: const Icon(Icons.drag_handle),
        ),
        BlockList(stack.slots['body']!, parent: stack.id),
      ]);
}
