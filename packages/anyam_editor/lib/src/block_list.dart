import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:anyam_core/anyam_core.dart';
import 'package:anyam_design_system/anyam_design_system.dart';
import 'workspace.dart';
import 'block_view.dart';

class BlockList extends ConsumerWidget {
  const BlockList(this.blocks, {super.key, this.parent, this.slot = 'body'});
  final List<Block> blocks;
  final String? parent;
  final String slot;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < blocks.length; i++) ...[
          _gap(ref, i),
          BlockView(blocks[i], key: ValueKey(blocks[i].id)),
        ],
        _gap(ref, blocks.length),
      ]);

  Widget _gap(WidgetRef ref, int i) => DragTarget<Block>(
        onWillAcceptWithDetails: (details) => ref.read(workspace).canDrop(
          details.data,
          parent: parent,
          slot: slot,
        ),
        onAcceptWithDetails: (details) => ref
            .read(workspace)
            .drop(details.data, parent: parent, slot: slot, index: i),
        builder: (_, candidates, rejected, ) => AnimatedContainer(
          child: SizedBox(
            key: ValueKey('gap-$parent-$slot-$i'),
            width: BlockGeometry.minimumBlockWidth,
            height: BlockGeometry.snapTargetExtent,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 100),
                curve: Curves.easeOut,
                width: BlockGeometry.minimumBlockWidth,
                height: candidates.isNotEmpty || rejected.isNotEmpty
                    ? BlockGeometry.activeSnapIndicatorHeight
                    : BlockGeometry.snapIndicatorHeight,
                decoration: BoxDecoration(
                  color: candidates.isNotEmpty
                      ? BlockInteraction.dropTargetFill
                      : rejected.isNotEmpty
                          ? BlockInteraction.invalidDropFill
                          : Colors.transparent,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ),
      );
}
