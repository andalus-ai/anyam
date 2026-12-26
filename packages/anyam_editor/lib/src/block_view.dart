import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:anyam_core/anyam_core.dart';
import 'package:anyam_design_system/anyam_design_system.dart';
import 'workspace.dart';
import 'block_list.dart';
import 'socket.dart';

const _white = TextStyle(color: Colors.white, fontWeight: FontWeight.w600);

class BlockView extends ConsumerWidget {
  const BlockView(this.block, {super.key});
  final Block block;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ws = ref.watch(workspace);
    final def = ws.registry[block.type];
    final header = Row(mainAxisSize: MainAxisSize.min, children: [
      const SizedBox(width: 12),
      BlockIcon(blockType: block.type, size: 18),
      const SizedBox(width: 6),
      for (final part in def.label.split(' '))
        if (part.startsWith('{'))
          _input(ws, def, part.substring(1, part.length - 1))
        else
          Text('$part ', style: _white),
      if (def.kind == 'statement')
        IconButton(
          tooltip: 'Delete block',
          icon: const Icon(Icons.close, size: 16, color: Colors.white),
          onPressed: () => ws.remove(block.id),
        ),
    ]);
    Widget surface(Widget head, [String? slot]) => BlockSurface(
        shape: def.shape,
        color: def.color,
        active: ws.active == block.id,
        header: head,
        child: slot == null
            ? null
            : BlockList(block.slots[slot]!, parent: block.id, slot: slot));
    final view = def.kind != 'statement'
        ? CustomPaint(
            painter: BlockPainter(def.shape, def.color, false),
            child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: header))
        : def.slots.isEmpty
            ? surface(header)
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final slot in def.slots)
                  surface(
                      slot == def.slots.first
                          ? header
                          : Padding(
                              padding: const EdgeInsets.all(14),
                              child: Text(slot, style: _white)),
                      slot),
              ]);
    return BlockPathHitTest(
      shape: def.shape,
      child: Draggable<Block>(
        data: block,
        feedback: Material(
            type: MaterialType.transparency,
            child: Chip(label: Text(block.type))),
        childWhenDragging: Opacity(opacity: .4, child: view),
        child: view,
      ),

    final body = def.slots.isEmpty
        ? null
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final slot in def.slots)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (slot != def.slots.first)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                        child: Text(slot, style: _white),
                      ),
                    BlockList(
                      block.slots[slot]!,
                      parent: block.id,
                      slot: slot,
                    ),
                  ],
                ),
            ],
          );

    final view = def.kind == 'statement'
        ? BlockSurface(
            shape: def.shape,
            color: def.color,
            active: ws.active == block.id,
            header: header,
            child: body,
          )
        : CustomPaint(
            painter: BlockPainter(def.shape, def.color, false),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: header,
            ),
          );

    final preview = def.kind == 'statement'
        ? BlockSurface(
            shape: def.shape,
            color: def.color,
            active: true,
            header: header,
            child: def.slots.isEmpty
                ? null
                : const SizedBox(width: 112, height: 24),
          )
        : CustomPaint(
            painter: BlockPainter(def.shape, def.color, true),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: header,
            ),
          );

    return Draggable<Block>(
      data: block,
      // Keep the grabbed point under the pointer instead of jumping the
      // preview's center to the cursor when dragging begins.
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: Material(
        type: MaterialType.transparency,
        child: Opacity(opacity: 0.92, child: preview),
      ),
      childWhenDragging: Opacity(
        opacity: BlockInteraction.disabledOpacity,
        child: view,
      ),
      child: view,
    );
  }

  Widget _input(Workspace ws, BlockDef def, String name) {
    final connector = def.inputConnector(name);
    final field = BlockInput(
      key: ValueKey('${block.id}.$name.${ws.revision}'),
      value: block.values[name]!,
      options: def.options[name],
      onChanged: (value) => ws.edit(block.id, name, value),
    );
    if (connector == null) return field;
    final plugged = block.inputs[name];
    return Socket(
      accepts: (candidate) => ws.canPlug(candidate, block.id, name),
      onDrop: (candidate) => ws.plug(candidate, block.id, name),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        reverseDuration: const Duration(milliseconds: 120),
        switchInCurve: Curves.easeOutBack,
        switchOutCurve: Curves.easeIn,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.94, end: 1).animate(animation),
            child: child,
          ),
        ),
        child: KeyedSubtree(
          key: ValueKey(plugged?.id ?? 'empty-${block.id}-$name'),
          child: plugged != null
              ? BlockView(plugged, key: ValueKey(plugged.id))
              : connector.kind == ConnectorKind.reporter
                  ? field
                  : CustomPaint(
                      painter: BlockPainter('boolean', 0xFF6E2A3C, false),
                      child: const SizedBox(width: 70, height: 28),
                    ),
        ),
      ),
    );
  }
}
