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

class BlockList extends ConsumerWidget {
  const BlockList(this.blocks, {super.key, this.parent, this.slot = 'body'});
  final List<Block> blocks;
  final String? parent;
  final String slot;

  // A plain Column: block surfaces measure intrinsic width, which scrolling
  // lists such as AnimatedList cannot report.
  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < blocks.length; i++) ...[
            _gap(ref, i),
            TweenAnimationBuilder<double>(
              key: ValueKey(blocks[i].id),
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 220),
              builder: (_, opacity, child) =>
                  Opacity(opacity: opacity, child: child),
              child: BlockView(blocks[i]),
            ),
          ],
          _gap(ref, blocks.length),
        ],
      );

  Widget _gap(WidgetRef ref, int i) => DragTarget<Block>(
        onWillAcceptWithDetails: (details) => ref.read(workspace).canDrop(
          details.data,
          parent: parent,
          slot: slot,
        ),
        onAcceptWithDetails: (details) => ref.read(workspace).drop(
          details.data,
          parent: parent,
          slot: slot,
          index: i,
        ),
        builder: (_, candidates, rejected) => SizedBox(
          key: ValueKey('gap-${parent}-${slot}-$i'),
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
