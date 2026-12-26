import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:anyam_core/anyam_core.dart';
import 'package:anyam_design_system/anyam_design_system.dart';
import 'workspace.dart';
import 'block_list.dart';
import 'block_view.dart';
import 'loose_stack.dart';

/// Snap a coordinate only when it is already close to the canvas grid.
double snapCanvasCoordinate(double value) {
  final grid = BlockGeometry.canvasGridSize;
  final nearest = (value / grid).roundToDouble() * grid;
  return (value - nearest).abs() <= BlockGeometry.canvasSnapThreshold
      ? nearest
      : value;
}

/// Convert a point in the visible viewport into the unscaled canvas scene.
Offset canvasScenePosition(
  TransformationController transformation,
  Offset viewportPosition,
) =>
    transformation.toScene(viewportPosition);

/// Free canvas: drop anywhere, or onto a gap to snap into the script.
class EditorPanel extends ConsumerStatefulWidget {
  const EditorPanel({super.key});

  @override
  ConsumerState<EditorPanel> createState() => _EditorPanelState();
}

class _EditorPanelState extends ConsumerState<EditorPanel> {
  final _transformation = TransformationController();
  final _viewportKey = GlobalKey();

  @override
  void dispose() {
    _transformation.dispose();
    super.dispose();
  }

  void _zoom(double factor) {
    final current = _transformation.value.getMaxScaleOnAxis();
    final next = (current * factor).clamp(0.25, 2.5);
    if (next == current) return;
    _transformation.value = _transformation.value.clone()
      ..scale(next / current);
  }

  void _resetView() {
    _transformation.value = Matrix4.identity();
  }

  @override
  Widget build(BuildContext context) {
    final ws = ref.watch(workspace);
    final script = <Block>[
      for (final b in ws.blocks)
        if (b.at == null) b
    ];

    return Column(
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Zoom out',
                  onPressed: () => _zoom(1 / 1.2),
                  icon: const Icon(Icons.remove),
                ),
                IconButton(
                  tooltip: 'Reset canvas view',
                  onPressed: _resetView,
                  icon: const Icon(Icons.center_focus_weak),
                ),
                IconButton(
                  tooltip: 'Zoom in',
                  onPressed: () => _zoom(1.2),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: SizedBox.expand(
            key: _viewportKey,
            child: InteractiveViewer(
              transformationController: _transformation,
              constrained: false,
              minScale: 0.25,
              maxScale: 2.5,
              boundaryMargin: const EdgeInsets.all(240),
              panEnabled: true,
              scaleEnabled: true,
              child: DragTarget<Block>(
                onAcceptWithDetails: (details) {
                  final viewport = _viewportKey.currentContext!
                      .findRenderObject()! as RenderBox;
                  final viewportPoint =
                      viewport.globalToLocal(details.offset);
                  final scenePoint =
                      canvasScenePosition(_transformation, viewportPoint);
                  ws.float(
                    details.data,
                    max(0, snapCanvasCoordinate(scenePoint.dx)),
                    max(0, snapCanvasCoordinate(scenePoint.dy)),
                  );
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
                          ],
                        ),
                      ),
                      for (final b in ws.blocks)
                        if (b.at case (final x, final y))
                          AnimatedPositioned(
                            key: ValueKey(b.id),
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            left: x,
                            top: y,
                            child: b.type == stackType
                                ? LooseStack(b)
                                : BlockView(b),
                          ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
