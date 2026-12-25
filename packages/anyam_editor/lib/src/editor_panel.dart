import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:anyam_core/anyam_core.dart';
import 'package:anyam_design_system/anyam_design_system.dart';
import 'workspace.dart';
import 'block_list.dart';
import 'block_view.dart';
import 'loose_stack.dart';

/// Free canvas: drop anywhere, or onto a gap to snap into the script.
class EditorPanel extends ConsumerWidget {
  const EditorPanel({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ws = ref.watch(workspace);
    final script = <Block>[
      for (final b in ws.blocks)
        if (b.at == null) b
    ];
    return SingleChildScrollView(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Builder(
          builder: (canvas) => DragTarget<Block>(
            onAcceptWithDetails: (d) {
              final box = canvas.findRenderObject()! as RenderBox;
              final p = box.globalToLocal(d.offset);
              ws.float(d.data, max(0, p.dx), max(0, p.dy));
            },
            builder: (_, __, ___) => CustomPaint(
              painter: Weave(),
              child: SizedBox(
                width: 1600,
                height: 1200,
                child: Stack(children: [
                  Positioned(
                    left: 16,
                    top: 16,
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('When start is pressed'),
                          BlockList(script),
                        ]),
                  ),
                  for (final b in ws.blocks)
                    if (b.at case (final x, final y))
                      Positioned(
                          key: ValueKey(b.id),
                          left: x,
                          top: y,
                          child: b.type == stackType
                              ? LooseStack(b)
                              : BlockView(b)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
