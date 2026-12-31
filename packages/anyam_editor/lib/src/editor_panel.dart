import 'dart:math';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:anyam_core/anyam_core.dart';
import 'package:anyam_design_system/anyam_design_system.dart';
import 'workspace.dart';
import 'block_list.dart';
import 'block_view.dart';
import 'loose_stack.dart';

const _canvasSize = Size(1600, 1200);
const _nudgeStep = 1.0;
const _largeNudgeStep = 16.0;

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
) => transformation.toScene(viewportPosition);

/// Calculate a centered transform that fits the complete canvas in a viewport.
Matrix4 canvasFitTransform(Size viewport, {Size scene = _canvasSize}) {
  final scale = min(
    (viewport.width - 32) / scene.width,
    (viewport.height - 32) / scene.height,
  ).clamp(0.05, 2.5);
  final dx = (viewport.width - scene.width * scale) / 2;
  final dy = (viewport.height - scene.height * scale) / 2;
  return Matrix4.identity()
    ..translate(dx, dy)
    ..scale(scale);
}

/// True when a marquee rectangle overlaps any part of a rendered block.
bool marqueeIntersectsBlockBounds(Rect selection, Rect blockBounds) =>
    selection.overlaps(blockBounds);

class CanvasSnapResult {
  const CanvasSnapResult(
    this.position, {
    this.verticalGuide,
    this.horizontalGuide,
  });
  final Offset position;
  final double? verticalGuide;
  final double? horizontalGuide;
}

/// Snap a dragged anchor to nearby block edges or centers.
CanvasSnapResult snapCanvasPosition(
  Offset position,
  Iterable<Rect> peers, {
  double threshold = 8,
}) {
  var x = position.dx;
  var y = position.dy;
  double? verticalGuide;
  double? horizontalGuide;
  var bestX = threshold + 0.001;
  var bestY = threshold + 0.001;
  for (final rect in peers) {
    for (final candidate in [rect.left, rect.center.dx, rect.right]) {
      final distance = (position.dx - candidate).abs();
      if (distance <= threshold && distance < bestX) {
        bestX = distance;
        x = candidate;
        verticalGuide = candidate;
      }
    }
    for (final candidate in [rect.top, rect.center.dy, rect.bottom]) {
      final distance = (position.dy - candidate).abs();
      if (distance <= threshold && distance < bestY) {
        bestY = distance;
        y = candidate;
        horizontalGuide = candidate;
      }
    }
  }
  return CanvasSnapResult(
    Offset(max(0, x), max(0, y)),
    verticalGuide: verticalGuide,
    horizontalGuide: horizontalGuide,
  );
}

/// Free canvas: drop anywhere, or onto a gap to snap into the script.
class EditorPanel extends ConsumerStatefulWidget {
  const EditorPanel({super.key});

  @override
  ConsumerState<EditorPanel> createState() => _EditorPanelState();
}

class _EditorPanelState extends ConsumerState<EditorPanel> {
  final _transformation = TransformationController();
  final _viewportKey = GlobalKey();
  final _canvasKey = GlobalKey();
  final _blockKeys = <String, GlobalKey>{};
  final _selectedBlockIds = <String>{};
  bool _marqueeAdditive = false;
  bool _marqueeMode = false;
  Offset? _marqueeStart;
  Offset? _marqueeCurrent;
  CanvasSnapResult? _dragSnap;

  Rect? get _marqueeRect =>
      _marqueeStart == null || _marqueeCurrent == null
          ? null
          : Rect.fromPoints(_marqueeStart!, _marqueeCurrent!);

  void _selectAll(Workspace ws) {
    setState(() {
      _selectedBlockIds
        ..clear()
        ..addAll(ws.blocks.where((b) => b.at != null).map((b) => b.id));
    });
  }

  void _finishMarquee(Workspace ws) {
    final rect = _marqueeRect;
    final canvasObject = _canvasKey.currentContext?.findRenderObject();
    if (rect != null && canvasObject is RenderBox && canvasObject.hasSize) {
      final hits = <String>{};
      for (final block in ws.blocks.where((b) => b.at != null)) {
        final object = _blockKeys[block.id]?.currentContext?.findRenderObject();
        if (object is! RenderBox || !object.hasSize) continue;
        final topLeft = canvasObject.globalToLocal(
          object.localToGlobal(Offset.zero),
        );
        final bottomRight = canvasObject.globalToLocal(
          object.localToGlobal(Offset(object.size.width, object.size.height)),
        );
        if (marqueeIntersectsBlockBounds(
          rect,
          Rect.fromPoints(topLeft, bottomRight),
        )) {
          hits.add(block.id);
        }
      }
      setState(() {
        if (!_marqueeAdditive) _selectedBlockIds.clear();
        _selectedBlockIds.addAll(hits);
      });
    }
    setState(() {
      _marqueeStart = null;
      _marqueeCurrent = null;
      _marqueeMode = false;
    });
  }

  void _selectBlock(String id) {
    final keyboard = HardwareKeyboard.instance;
    final additive = keyboard.isShiftPressed;
    final toggle = keyboard.isControlPressed || keyboard.isMetaPressed;
    setState(() {
      if (toggle) {
        if (!_selectedBlockIds.add(id)) _selectedBlockIds.remove(id);
      } else if (additive) {
        _selectedBlockIds.add(id);
      } else if (!_selectedBlockIds.contains(id)) {
        _selectedBlockIds
          ..clear()
          ..add(id);
      }
    });
  }

  void _updateDragSnap(Workspace ws, DragTargetDetails<Block> details) {
    final viewport = _viewportKey.currentContext?.findRenderObject();
    final canvas = _canvasKey.currentContext?.findRenderObject();
    if (viewport is! RenderBox || canvas is! RenderBox || !canvas.hasSize)
      return;
    final viewportPoint = viewport.globalToLocal(details.offset);
    final pointer = canvasScenePosition(_transformation, viewportPoint);
    final peers = <Rect>[];
    for (final block in ws.blocks.where(
      (b) => b.at != null && b.id != details.data.id,
    )) {
      final object = _blockKeys[block.id]?.currentContext?.findRenderObject();
      if (object is! RenderBox || !object.hasSize) continue;
      final topLeft = canvas.globalToLocal(object.localToGlobal(Offset.zero));
      final bottomRight = canvas.globalToLocal(
        object.localToGlobal(Offset(object.size.width, object.size.height)),
      );
      peers.add(Rect.fromPoints(topLeft, bottomRight));
    }
    final next = snapCanvasPosition(pointer, peers);
    if (_dragSnap?.position == next.position &&
        _dragSnap?.verticalGuide == next.verticalGuide &&
        _dragSnap?.horizontalGuide == next.horizontalGuide)
      return;
    setState(() => _dragSnap = next);
  }

  void _nudgeSelection(Workspace ws, double dx, double dy) {
    if (_selectedBlockIds.isEmpty) return;
    ws.moveFloatingBlocks(_selectedBlockIds, dx, dy);
  }

  void _deleteSelection(Workspace ws) {
    ws.removeMany(_selectedBlockIds);
    setState(_selectedBlockIds.clear);
  }

  @override
  void dispose() {
    _transformation.dispose();
    super.dispose();
  }

  void _zoom(double factor) {
    final current = _transformation.value.getMaxScaleOnAxis();
    final next = (current * factor).clamp(0.25, 2.5);
    if (next == current) return;
    _transformation.value =
        _transformation.value.clone()..scale(next / current);
  }

  void _resetView() {
    _transformation.value = Matrix4.identity();
  }

  void _fitToCanvas() {
    final box = _viewportKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    _transformation.value = canvasFitTransform(box.size);
  }

  Block? _findBlock(List<Block> blocks, String id) {
    for (final block in blocks) {
      if (block.id == id) return block;
      final nested = _findBlock(block.inputs.values.toList(), id);
      if (nested != null) return nested;
      for (final slot in block.slots.values) {
        final nested = _findBlock(slot, id);
        if (nested != null) return nested;
      }
    }
    return null;
  }

  void _jumpToScene(Offset scenePoint) {
    final box = _viewportKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final scale = _transformation.value.getMaxScaleOnAxis();
    final center = box.size.center(Offset.zero);
    _transformation.value =
        Matrix4.identity()
          ..translate(
            center.dx - scenePoint.dx * scale,
            center.dy - scenePoint.dy * scale,
          )
          ..scale(scale);
  }

  @override
  Widget build(BuildContext context) {
    final ws = ref.watch(workspace);
    final script = <Block>[
      for (final b in ws.blocks)
        if (b.at == null) b,
    ];

    final latestTrace = ws.runtimeTrace.isEmpty ? null : ws.runtimeTrace.last;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.delete):
            () => _deleteSelection(ws),
        const SingleActivator(LogicalKeyboardKey.backspace):
            () => _deleteSelection(ws),
        const SingleActivator(LogicalKeyboardKey.escape):
            () => setState(() {
              _selectedBlockIds.clear();
              _marqueeMode = false;
              _marqueeStart = null;
              _marqueeCurrent = null;
            }),
        const SingleActivator(LogicalKeyboardKey.keyA, control: true):
            () => _selectAll(ws),
        const SingleActivator(LogicalKeyboardKey.keyA, meta: true):
            () => _selectAll(ws),
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true): ws.undo,
        const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): ws.undo,
        const SingleActivator(LogicalKeyboardKey.keyY, control: true): ws.redo,
        const SingleActivator(LogicalKeyboardKey.keyY, meta: true): ws.redo,
        const SingleActivator(LogicalKeyboardKey.arrowLeft):
            () => _nudgeSelection(ws, -_nudgeStep, 0),
        const SingleActivator(LogicalKeyboardKey.arrowRight):
            () => _nudgeSelection(ws, _nudgeStep, 0),
        const SingleActivator(LogicalKeyboardKey.arrowUp):
            () => _nudgeSelection(ws, 0, -_nudgeStep),
        const SingleActivator(LogicalKeyboardKey.arrowDown):
            () => _nudgeSelection(ws, 0, _nudgeStep),
        const SingleActivator(LogicalKeyboardKey.arrowLeft, shift: true):
            () => _nudgeSelection(ws, -_largeNudgeStep, 0),
        const SingleActivator(LogicalKeyboardKey.arrowRight, shift: true):
            () => _nudgeSelection(ws, _largeNudgeStep, 0),
        const SingleActivator(LogicalKeyboardKey.arrowUp, shift: true):
            () => _nudgeSelection(ws, 0, -_largeNudgeStep),
        const SingleActivator(LogicalKeyboardKey.arrowDown, shift: true):
            () => _nudgeSelection(ws, 0, _largeNudgeStep),
      },
      child: Focus(
        autofocus: true,
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip:
                            _marqueeMode
                                ? 'Cancel area selection'
                                : 'Select blocks by dragging a rectangle',
                        onPressed:
                            () => setState(() {
                              _marqueeMode = !_marqueeMode;
                              _marqueeStart = null;
                              _marqueeCurrent = null;
                            }),
                        icon: Icon(
                          _marqueeMode
                              ? Icons.close_fullscreen
                              : Icons.select_all,
                        ),
                      ),
                      if (_selectedBlockIds.isNotEmpty) ...[
                        Text('${_selectedBlockIds.length} selected'),
                        IconButton(
                          tooltip: 'Delete selected blocks',
                          onPressed: () => _deleteSelection(ws),
                          icon: const Icon(Icons.delete_outline),
                        ),
                        IconButton(
                          tooltip: 'Clear selection',
                          onPressed: () => setState(_selectedBlockIds.clear),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                      IconButton(
                        tooltip: 'Fit canvas to view',
                        onPressed: _fitToCanvas,
                        icon: const Icon(Icons.fit_screen),
                      ),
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
            ),
            if (ws.runtimeTrace.isNotEmpty || ws.runtimeDiagnostic != null)
              _ExecutionInspector(
                trace: ws.runtimeTrace,
                diagnostic: ws.runtimeDiagnostic,
                latest: latestTrace,
                frames: ws.executionFrames,
                variables: ws.variables,
                watchedVariables: ws.watchedVariables,
                watchedValues: ws.watchedValues,
                variableChanges: ws.currentVariableChanges,
                variableBreakpoints: ws.variableBreakpoints,
                sourceBreakpoints: ws.sourceBreakpoints,
                onSetSourceBreakpointEnabled: ws.setSourceBreakpointEnabled,
                onRemoveSourceBreakpoint: ws.removeSourceBreakpoint,
                onAddBreakpoint: ws.addVariableBreakpoint,
                onRemoveBreakpoint: ws.removeVariableBreakpoint,
                onAddWatch: ws.addVariableWatch,
                onRemoveWatch: ws.removeVariableWatch,
                selectedIndex: ws.selectedTraceIndex,
                onSelect: ws.selectTraceEvent,
                isRunning: ws.canControlExecution,
                isPaused: ws.executionPaused,
                onPause: ws.pauseExecution,
                onResume: ws.resumeExecution,
                onStepInto: ws.stepInto,
                onStepOver: ws.stepOver,
                onJumpToBlock: (id) {
                  final block = _findBlock(ws.blocks, id);
                  if (block?.at case (final x, final y)) {
                    _jumpToScene(Offset(x, y));
                  }
                },
              ),
            Expanded(
              child: SizedBox.expand(
                key: _viewportKey,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: InteractiveViewer(
                        transformationController: _transformation,
                        constrained: false,
                        minScale: 0.25,
                        maxScale: 2.5,
                        boundaryMargin: const EdgeInsets.all(240),
                        panEnabled: !_marqueeMode,
                        scaleEnabled: true,
                        child: DragTarget<Block>(
                          onMove: (details) => _updateDragSnap(ws, details),
                          onLeave: (_) => setState(() => _dragSnap = null),
                          onAcceptWithDetails: (details) {
                            final viewport =
                                _viewportKey.currentContext!.findRenderObject()!
                                    as RenderBox;
                            final viewportPoint = viewport.globalToLocal(
                              details.offset,
                            );
                            final scenePoint = canvasScenePosition(
                              _transformation,
                              viewportPoint,
                            );
                            final target =
                                _dragSnap?.position ??
                                Offset(
                                  max(0, snapCanvasCoordinate(scenePoint.dx)),
                                  max(0, snapCanvasCoordinate(scenePoint.dy)),
                                );
                            setState(() => _dragSnap = null);
                            ws.floatSelected(
                              details.data,
                              target.dx,
                              target.dy,
                              _selectedBlockIds,
                            );
                          },
                          builder:
                              (_, __, ___) => CustomPaint(
                                painter: Weave(),
                                child: SizedBox(
                                  width: _canvasSize.width,
                                  height: _canvasSize.height,
                                  key: _canvasKey,
                                  child: Stack(
                                    children: [
                                      Positioned.fill(
                                        child: IgnorePointer(
                                          child: CustomPaint(
                                            painter: _SnapGuidePainter(
                                              _dragSnap,
                                            ),
                                          ),
                                        ),
                                      ),
                                      Positioned.fill(
                                        child: GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onPanStart:
                                              _marqueeMode
                                                  ? (details) => setState(() {
                                                    _marqueeAdditive =
                                                        HardwareKeyboard
                                                            .instance
                                                            .isShiftPressed;
                                                    _marqueeStart =
                                                        details.localPosition;
                                                    _marqueeCurrent =
                                                        details.localPosition;
                                                  })
                                                  : null,
                                          onPanUpdate:
                                              _marqueeMode
                                                  ? (details) => setState(
                                                    () =>
                                                        _marqueeCurrent =
                                                            details
                                                                .localPosition,
                                                  )
                                                  : null,
                                          onPanEnd:
                                              _marqueeMode
                                                  ? (_) => _finishMarquee(ws)
                                                  : null,
                                          child: CustomPaint(
                                            painter: _MarqueePainter(
                                              _marqueeRect,
                                            ),
                                            child: const SizedBox.expand(),
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        left: 16,
                                        top: 16,
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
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
                                            duration: const Duration(
                                              milliseconds: 220,
                                            ),
                                            curve: Curves.easeOutCubic,
                                            left: x,
                                            top: y,
                                            child: Builder(
                                              builder: (context) {
                                                final blockKey = _blockKeys
                                                    .putIfAbsent(
                                                      b.id,
                                                      GlobalKey.new,
                                                    );
                                                return KeyedSubtree(
                                                  key: blockKey,
                                                  child: GestureDetector(
                                                    behavior:
                                                        HitTestBehavior
                                                            .translucent,
                                                    onTap:
                                                        () =>
                                                            _selectBlock(b.id),
                                                    child: Stack(
                                                      clipBehavior: Clip.none,
                                                      children: [
                                                        Container(
                                                          decoration:
                                                              _selectedBlockIds
                                                                      .contains(
                                                                        b.id,
                                                                      )
                                                                  ? BoxDecoration(
                                                                    border: Border.all(
                                                                      color:
                                                                          Theme.of(
                                                                            context,
                                                                          ).colorScheme.secondary,
                                                                      width: 2,
                                                                    ),
                                                                    borderRadius:
                                                                        BorderRadius.circular(
                                                                          6,
                                                                        ),
                                                                  )
                                                                  : null,
                                                          child:
                                                              b.type ==
                                                                      stackType
                                                                  ? LooseStack(
                                                                    b,
                                                                  )
                                                                  : BlockView(
                                                                    b,
                                                                  ),
                                                        ),
                                                        Positioned(
                                                          top: -12,
                                                          right: -12,
                                                          child: Material(
                                                            color:
                                                                Colors
                                                                    .transparent,
                                                            child: IconButton(
                                                              tooltip:
                                                                  ws.isSourceBreakpointEnabled(
                                                                        b.id,
                                                                      )
                                                                      ? 'Disable breakpoint on ${b.id}'
                                                                      : ws.hasSourceBreakpoint(
                                                                        b.id,
                                                                      )
                                                                      ? 'Enable breakpoint on ${b.id}'
                                                                      : 'Add breakpoint on ${b.id}',
                                                              visualDensity:
                                                                  VisualDensity
                                                                      .compact,
                                                              constraints:
                                                                  const BoxConstraints(
                                                                    minWidth:
                                                                        30,
                                                                    minHeight:
                                                                        30,
                                                                  ),
                                                              padding:
                                                                  EdgeInsets
                                                                      .zero,
                                                              onPressed: () {
                                                                if (ws
                                                                    .hasSourceBreakpoint(
                                                                      b.id,
                                                                    )) {
                                                                  ws.setSourceBreakpointEnabled(
                                                                    b.id,
                                                                    !ws.isSourceBreakpointEnabled(
                                                                      b.id,
                                                                    ),
                                                                  );
                                                                } else {
                                                                  ws.addSourceBreakpoint(
                                                                    b.id,
                                                                  );
                                                                }
                                                              },
                                                              icon: Icon(
                                                                Icons.circle,
                                                                size: 14,
                                                                color:
                                                                    ws.isSourceBreakpointEnabled(
                                                                          b.id,
                                                                        )
                                                                        ? Theme.of(
                                                                          context,
                                                                        ).colorScheme.error
                                                                        : ws.hasSourceBreakpoint(
                                                                          b.id,
                                                                        )
                                                                        ? Theme.of(
                                                                          context,
                                                                        ).colorScheme.outline
                                                                        : Theme.of(
                                                                          context,
                                                                        ).colorScheme.outlineVariant,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                );
                                              },
                                            ),
                                          ),
                                    ],
                                  ),
                                ),
                              ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 16,
                      bottom: 16,
                      child: _CanvasMinimap(
                        blocks: ws.blocks.where((b) => b.at != null).toList(),
                        transformation: _transformation,
                        viewportSize:
                            _viewportKey.currentContext?.findRenderObject()
                                    is RenderBox
                                ? (_viewportKey.currentContext!
                                            .findRenderObject()!
                                        as RenderBox)
                                    .size
                                : Size.zero,
                        onTap: _jumpToScene,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SnapGuidePainter extends CustomPainter {
  const _SnapGuidePainter(this.snap);
  final CanvasSnapResult? snap;

  @override
  void paint(Canvas canvas, Size size) {
    final result = snap;
    if (result == null) return;
    final paint =
        Paint()
          ..color = const Color(0xFFE6A23C)
          ..strokeWidth = 1.25;
    if (result.verticalGuide case final x?) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    if (result.horizontalGuide case final y?) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SnapGuidePainter oldDelegate) =>
      oldDelegate.snap?.position != snap?.position ||
      oldDelegate.snap?.verticalGuide != snap?.verticalGuide ||
      oldDelegate.snap?.horizontalGuide != snap?.horizontalGuide;
}

class _MarqueePainter extends CustomPainter {
  const _MarqueePainter(this.rect);
  final Rect? rect;

  @override
  void paint(Canvas canvas, Size size) {
    final selection = rect;
    if (selection == null) return;
    canvas.drawRect(selection, Paint()..color = const Color(0x334C97FF));
    canvas.drawRect(
      selection,
      Paint()
        ..color = const Color(0xFF4C97FF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(covariant _MarqueePainter oldDelegate) =>
      oldDelegate.rect != rect;
}

class _CanvasMinimap extends StatelessWidget {
  const _CanvasMinimap({
    required this.blocks,
    required this.transformation,
    required this.viewportSize,
    required this.onTap,
  });

  final List<Block> blocks;
  final TransformationController transformation;
  final Size viewportSize;
  final ValueChanged<Offset> onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTapDown: (details) {
      const mapSize = Size(176, 132);
      final point = details.localPosition;
      onTap(
        Offset(
          (point.dx / mapSize.width * _canvasSize.width).clamp(
            0,
            _canvasSize.width,
          ),
          (point.dy / mapSize.height * _canvasSize.height).clamp(
            0,
            _canvasSize.height,
          ),
        ),
      );
    },
    child: Container(
      width: 176,
      height: 132,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface.withOpacity(0.94),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
        borderRadius: BorderRadius.circular(8),
        boxShadow: const [BoxShadow(blurRadius: 8, color: Color(0x33000000))],
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: _CanvasMinimapPainter(
          blocks: blocks,
          transformation: transformation,
          viewportSize: viewportSize,
        ),
      ),
    ),
  );
}

class _CanvasMinimapPainter extends CustomPainter {
  _CanvasMinimapPainter({
    required this.blocks,
    required this.transformation,
    required this.viewportSize,
  }) : super(repaint: transformation);

  final List<Block> blocks;
  final TransformationController transformation;
  final Size viewportSize;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / _canvasSize.width;
    final sy = size.height / _canvasSize.height;
    final blockPaint = Paint()..color = const Color(0xFF4C97FF);
    for (final block in blocks) {
      if (block.at case (final x, final y)) {
        canvas.drawRect(Rect.fromLTWH(x * sx, y * sy, 7, 4), blockPaint);
      }
    }

    if (viewportSize.isEmpty) return;
    final topLeft = transformation.toScene(Offset.zero);
    final bottomRight = transformation.toScene(
      Offset(viewportSize.width, viewportSize.height),
    );
    final visible = Rect.fromPoints(
      topLeft,
      bottomRight,
    ).intersect(Offset.zero & _canvasSize);
    if (!visible.isEmpty) {
      canvas.drawRect(
        Rect.fromLTRB(
          visible.left * sx,
          visible.top * sy,
          visible.right * sx,
          visible.bottom * sy,
        ),
        Paint()
          ..color = const Color(0xAAFFC53D)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CanvasMinimapPainter oldDelegate) =>
      oldDelegate.blocks != blocks ||
      oldDelegate.transformation.value != transformation.value ||
      oldDelegate.viewportSize != viewportSize;
}

class _ExecutionInspector extends StatelessWidget {
  const _ExecutionInspector({
    required this.trace,
    required this.diagnostic,
    required this.latest,
    required this.frames,
    required this.variables,
    required this.watchedVariables,
    required this.watchedValues,
    required this.variableChanges,
    required this.variableBreakpoints,
    required this.sourceBreakpoints,
    required this.onSetSourceBreakpointEnabled,
    required this.onRemoveSourceBreakpoint,
    required this.onAddBreakpoint,
    required this.onRemoveBreakpoint,
    required this.onAddWatch,
    required this.onRemoveWatch,
    required this.selectedIndex,
    required this.onSelect,
    required this.onJumpToBlock,
    required this.isRunning,
    required this.isPaused,
    required this.onPause,
    required this.onResume,
    required this.onStepInto,
    required this.onStepOver,
  });
  final List<RuntimeTraceEvent> trace;
  final List<MachineExecutionFrame> frames;
  final Map<String, num> variables;
  final Set<String> watchedVariables;
  final Map<String, num?> watchedValues;
  final List<VariableChange> variableChanges;
  final List<VariableBreakpoint> variableBreakpoints;
  final List<SourceBreakpoint> sourceBreakpoints;
  final void Function(String, bool) onSetSourceBreakpointEnabled;
  final ValueChanged<String> onRemoveSourceBreakpoint;
  final bool Function(String) onAddBreakpoint;
  final ValueChanged<String> onRemoveBreakpoint;
  final bool Function(String) onAddWatch;
  final ValueChanged<String> onRemoveWatch;
  final RuntimeDiagnostic? diagnostic;
  final RuntimeTraceEvent? latest;
  final int? selectedIndex;
  final ValueChanged<int> onSelect;
  final ValueChanged<String> onJumpToBlock;
  final bool isRunning;
  final bool isPaused;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onStepInto;
  final VoidCallback onStepOver;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final failure = diagnostic;
    return Material(
      color:
          failure == null
              ? colors.surfaceContainerHighest
              : colors.errorContainer,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Icon(Icons.bug_report_outlined, size: 16),
                Text('${trace.length} instruction visits'),
                if (isRunning && !isPaused)
                  IconButton(
                    tooltip: 'Pause execution',
                    visualDensity: VisualDensity.compact,
                    onPressed: onPause,
                    icon: const Icon(Icons.pause, size: 18),
                  ),
                if (isRunning && isPaused) ...[
                  IconButton(
                    tooltip: 'Resume execution',
                    visualDensity: VisualDensity.compact,
                    onPressed: onResume,
                    icon: const Icon(Icons.play_arrow, size: 18),
                  ),
                  IconButton(
                    tooltip: 'Step into (one instruction)',
                    visualDensity: VisualDensity.compact,
                    onPressed: onStepInto,
                    icon: const Icon(Icons.skip_next, size: 18),
                  ),
                  IconButton(
                    tooltip: 'Step over (current source block)',
                    visualDensity: VisualDensity.compact,
                    onPressed: onStepOver,
                    icon: const Icon(Icons.redo, size: 18),
                  ),
                ],
                if (latest != null)
                  Text(
                    'Last: #${latest!.instructionIndex ?? '-'} ${latest!.op?.name ?? 'instruction'} · ${latest!.blockId}',
                  ),
                if (failure != null)
                  Text(
                    'Error at #${failure.instructionIndex ?? '-'} ${failure.op?.name ?? ''} · ${failure.blockId}: ${failure.message}',
                    style: TextStyle(color: colors.onErrorContainer),
                  ),
              ],
            ),
            if (frames.isNotEmpty || variables.isNotEmpty)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(left: 8, bottom: 6),
                dense: true,
                title: Text(
                  'Execution context · ${frames.length} frames · ${variables.length} variables',
                ),
                children: [
                  if (frames.isNotEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Source stack',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          for (final frame in frames)
                            Padding(
                              padding: EdgeInsets.only(
                                left: frame.depth * 12.0,
                                top: 2,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    frame.kind == 'loop'
                                        ? Icons.repeat
                                        : Icons.account_tree_outlined,
                                    size: 14,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(frame.blockId),
                                  if (frame.kind == 'loop')
                                    Text(
                                      ' · iteration ${frame.iteration}/${frame.totalIterations}',
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  if (variables.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Variables',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    for (final entry
                        in (variables.entries.toList()
                          ..sort((a, b) => a.key.compareTo(b.key))))
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text('${entry.key} = ${entry.value}'),
                      ),
                  ],
                ],
              ),
            if (watchedVariables.isNotEmpty ||
                frames.isNotEmpty ||
                variables.isNotEmpty)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(left: 8, bottom: 6),
                dense: true,
                title: Text('Variable watches · ${watchedVariables.length}'),
                children: [
                  TextField(
                    key: const ValueKey('variable-watch-input'),
                    decoration: const InputDecoration(
                      isDense: true,
                      hintText: 'Variable name',
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: onAddWatch,
                  ),
                  for (final name in watchedVariables.toList()..sort())
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '$name = ${watchedValues[name]?.toString() ?? '<not set>'}',
                          ),
                        ),
                        IconButton(
                          tooltip: 'Remove watch for $name',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => onRemoveWatch(name),
                          icon: const Icon(Icons.close, size: 16),
                        ),
                      ],
                    ),
                ],
              ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(left: 8, bottom: 6),
              dense: true,
              title: Text('Source breakpoints · ${sourceBreakpoints.length}'),
              children: [
                if (sourceBreakpoints.isEmpty)
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Use the marker on a canvas block to add a breakpoint.',
                    ),
                  ),
                for (final breakpoint in sourceBreakpoints)
                  Row(
                    children: [
                      Expanded(child: Text(breakpoint.blockId)),
                      Checkbox(
                        value: breakpoint.enabled,
                        visualDensity: VisualDensity.compact,
                        onChanged:
                            (enabled) => onSetSourceBreakpointEnabled(
                              breakpoint.blockId,
                              enabled ?? false,
                            ),
                      ),
                      IconButton(
                        tooltip:
                            'Remove source breakpoint ${breakpoint.blockId}',
                        visualDensity: VisualDensity.compact,
                        onPressed:
                            () => onRemoveSourceBreakpoint(breakpoint.blockId),
                        icon: const Icon(Icons.close, size: 16),
                      ),
                    ],
                  ),
              ],
            ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(left: 8, bottom: 6),
              dense: true,
              title: Text(
                'Conditional breakpoints · ${variableBreakpoints.length}',
              ),
              children: [
                TextField(
                  key: const ValueKey('variable-breakpoint-input'),
                  decoration: const InputDecoration(
                    isDense: true,
                    hintText: 'e.g. count >= 10',
                    helperText:
                        'Pauses when the variable changes to a matching numeric value.',
                    border: OutlineInputBorder(),
                  ),
                  onSubmitted: onAddBreakpoint,
                ),
                for (final breakpoint in variableBreakpoints)
                  Row(
                    children: [
                      Expanded(child: Text(breakpoint.expression)),
                      IconButton(
                        tooltip: 'Remove breakpoint ${breakpoint.expression}',
                        visualDensity: VisualDensity.compact,
                        onPressed:
                            () => onRemoveBreakpoint(breakpoint.expression),
                        icon: const Icon(Icons.close, size: 16),
                      ),
                    ],
                  ),
              ],
            ),
            if (variableChanges.isNotEmpty)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(left: 8, bottom: 6),
                dense: true,
                initiallyExpanded: true,
                title: Text('Changes at this step · ${variableChanges.length}'),
                children: [
                  for (final change in variableChanges)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${change.name}: ${change.previousValue?.toString() ?? '<unset>'} → ${change.value?.toString() ?? '<unset>'}',
                        style: TextStyle(color: colors.primary),
                      ),
                    ),
                ],
              ),
            if (trace.isNotEmpty) ...[
              const SizedBox(height: 6),
              SizedBox(
                height: 34,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (var i = 0; i < trace.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () {
                            onSelect(i);
                            onJumpToBlock(trace[i].blockId);
                          },
                          child: Container(
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(horizontal: 9),
                            decoration: BoxDecoration(
                              color:
                                  selectedIndex == i
                                      ? colors.secondaryContainer
                                      : colors.surface,
                              border: Border.all(
                                color:
                                    selectedIndex == i
                                        ? colors.secondary
                                        : colors.outlineVariant,
                              ),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '#${trace[i].instructionIndex ?? i} ${trace[i].op?.name ?? 'op'} · ${trace[i].blockId}',
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
