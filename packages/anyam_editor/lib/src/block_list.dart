import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:anyam_core/anyam_core.dart';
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
        onWillAcceptWithDetails: (d) =>
            ref.read(workspace).registry[d.data.type].kind == 'statement',
        onAcceptWithDetails: (d) => ref
            .read(workspace)
            .drop(d.data, parent: parent, slot: slot, index: i),
        builder: (_, over, __) => Container(
          key: ValueKey('gap-$parent-$slot-$i'),
          width: 160,
          height: over.isNotEmpty ? 32 : (i == blocks.length ? 24 : 7),
          color: over.isNotEmpty ? const Color(0x66FFC53D) : null,
        ),
      );
}
