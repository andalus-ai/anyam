import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:anyam_core/anyam_core.dart';
import 'package:anyam_design_system/anyam_design_system.dart';
import 'workspace.dart';
import 'block_view.dart';

/// A statement insertion target with a stable hit area and visual preview.
class BlockDropIndicator<T extends Object> extends StatelessWidget {
  const BlockDropIndicator({
    super.key,
    required this.targetKey,
    required this.accepts,
    required this.onAccept,
    required this.height,
    this.width = 160,
  });

  /// Identifies this insertion position in a list.
  final Key targetKey;
  final bool Function(T value) accepts;
  final ValueChanged<T> onAccept;
  final double height;
  final double width;

  @override
  Widget build(BuildContext context) => DragTarget<T>(
        onWillAcceptWithDetails: (details) => accepts(details.data),
        onAcceptWithDetails: (details) => onAccept(details.data),
        builder: (context, candidates, rejected) {
          final active = candidates.isNotEmpty;
          return SizedBox(
            key: targetKey,
            width: width,
            // Keep the hit region the same size while hovering. Expanding it
            // would move neighbouring gaps and make the target jump under
            // the pointer during a drag.
            height: height,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: active ? const Color(0x22FFC53D) : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
              ),
              alignment: Alignment.center,
              child: AnimatedContainer(
                key: active
                    ? const ValueKey('block-drop-indicator-active')
                    : const ValueKey('block-drop-indicator-idle'),
                duration: const Duration(milliseconds: 120),
                width: active ? width - 24 : 0,
                height: active ? 4 : 2,
                decoration: BoxDecoration(
                  color: active ? const Color(0xFFFFC53D) : Colors.transparent,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          );
        },
      );
}

class BlockList extends ConsumerStatefulWidget {
  const BlockList(this.blocks, {super.key, this.parent, this.slot = 'body'});
  final List<Block> blocks;
  final String? parent;
  final String slot;

  @override
  ConsumerState<BlockList> createState() => _BlockListState();
}

class _BlockListState extends ConsumerState<BlockList> {
  final _listKey = GlobalKey<AnimatedListState>();
  late List<Block> _items;

  @override
  void initState() {
    super.initState();
    _items = List<Block>.of(widget.blocks);
  }

  @override
  void didUpdateWidget(covariant BlockList oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncItems(widget.blocks);
  }

  void _syncItems(List<Block> next) {
    final desired = List<Block>.of(next);
    // Remove entries that no longer occupy their previous position. Reinsert
    // moved entries so AnimatedList can animate both sides of a reorder.
    for (var i = _items.length - 1; i >= 0; i--) {
      final id = _items[i].id;
      final desiredIndex = desired.indexWhere((item) => item.id == id);
      if (desiredIndex < 0 || desiredIndex != i) {
        final removed = _items.removeAt(i);
        _listKey.currentState?.removeItem(
          i,
          (context, animation) => _transition(removed, animation),
          duration: const Duration(milliseconds: 180),
        );
      }
    }

    for (var i = 0; i < desired.length; i++) {
      if (i < _items.length && _items[i].id == desired[i].id) {
        _items[i] = desired[i];
        continue;
      }
      final block = desired[i];
      _items.insert(i, block);
      _listKey.currentState?.insertItem(
        i,
        duration: const Duration(milliseconds: 220),
      );
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedList(
            key: _listKey,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            initialItemCount: _items.length,
            itemBuilder: (context, index, animation) =>
                _transition(_items[index], animation, index: index),
          ),
          _gap(ref, _items.length),
        ],
      );

  Widget _transition(Block block, Animation<double> animation,
          {int? index}) =>
      SizeTransition(
        sizeFactor: animation,
        axisAlignment: -1,
        child: FadeTransition(
          opacity: animation,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (index != null) _gap(ref, index),
              BlockView(block, key: ValueKey(block.id)),
            ],
          ),
        ),
      );

  Widget _gap(WidgetRef ref, int i) => DragTarget<Block>(
        onWillAcceptWithDetails: (details) => ref.read(workspace).canDrop(
          details.data,
          parent: widget.parent,
          slot: widget.slot,
        ),
        onAcceptWithDetails: (details) => ref.read(workspace).drop(
          details.data,
          parent: widget.parent,
          slot: widget.slot,
          index: i,
        ),
        builder: (_, candidates, rejected) => SizedBox(
          key: ValueKey('gap-${widget.parent}-${widget.slot}-$i'),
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
      );
}
