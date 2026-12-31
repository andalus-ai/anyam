import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:anyam_core/anyam_core.dart';
import 'workspace.dart';

class Palette extends ConsumerWidget {
  const Palette({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ws = ref.watch(workspace);
    return DragTarget<Block>(
      onAcceptWithDetails: (d) => ws.remove(d.data.id),
      builder:
          (_, __, ___) => SizedBox(
            width: 140,
            child: ListView(
              padding: const EdgeInsets.all(8),
              children: [
                for (final d in ws.registry.all)
                  Draggable<Block>(
                    data: ws.create(d.type),
                    feedback: Material(
                      type: MaterialType.transparency,
                      child: Chip(label: Text(d.label)),
                    ),
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: Color(d.color),
                      ),
                      onPressed:
                          () =>
                              d.kind == 'event'
                                  ? ws.float(ws.create(d.type), 360, 16)
                                  : ws.drop(
                                    ws.create(d.type),
                                    index: ws.blocks.length,
                                  ),
                      child: Text(d.type),
                    ),
                  ),
              ],
            ),
          ),
    );
  }
}
