import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:anyam_core/anyam_core.dart';
import 'package:anyam_editor/anyam_editor.dart';

void main() {
  testWidgets('shows an insertion line and accepts an allowed dragged item', (
    tester,
  ) async {
    int? accepted;
    await tester.pumpWidget(
      MaterialApp(
        home: Column(
          children: [
            Draggable<int>(
              data: 7,
              feedback: const Material(child: Text('dragging')),
              child: const Text('drag me'),
            ),
            BlockDropIndicator<int>(
              targetKey: const ValueKey('target'),
              accepts: (_) => true,
              onAccept: (value) => accepted = value,
              height: 24,
            ),
          ],
        ),
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('drag me')),
    );
    await gesture.moveTo(
      tester.getCenter(find.byKey(const ValueKey('target'))),
    );
    await tester.pump();

    expect(
      find.byKey(const ValueKey('block-drop-indicator-active')),
      findsOneWidget,
    );

    await gesture.up();
    await tester.pumpAndSettle();

    expect(accepted, 7);
  });

  testWidgets('does not accept a rejected dragged item', (tester) async {
    var accepted = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Column(
          children: [
            Draggable<int>(
              data: 7,
              feedback: const Material(child: Text('dragging')),
              child: const Text('drag me'),
            ),
            BlockDropIndicator<int>(
              targetKey: const ValueKey('target'),
              accepts: (_) => false,
              onAccept: (_) => accepted = true,
              height: 24,
            ),
          ],
        ),
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('drag me')),
    );
    await gesture.moveTo(
      tester.getCenter(find.byKey(const ValueKey('target'))),
    );
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(accepted, isFalse);
    expect(
      find.byKey(const ValueKey('block-drop-indicator-active')),
      findsNothing,
    );
  });

  testWidgets('drops a statement at the exact selected list position', (
    tester,
  ) async {
    final registry =
        BlockRegistry()..register(
          BlockDef(
            'step',
            'step',
            'stack',
            0xFF336699,
            const {},
            (_, __) => Object(),
          ),
        );
    final ws = Workspace(registry);
    final first = Block('first', 'step', const {});
    final second = Block('second', 'step', const {});
    final inserted = Block('inserted', 'step', const {});
    ws.blocks = [first, second];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [workspace.overrideWith((ref) => ws)],
        child: MaterialApp(
          builder: (_, child) => Material(child: child),
          home: Column(
            children: [
              Draggable<Block>(
                data: inserted,
                feedback: const Material(child: Text('dragging')),
                child: const Text('drag statement'),
              ),
              BlockList(ws.blocks),
            ],
          ),
        ),
      ),
    );

    final target = find.byKey(const ValueKey('gap-null-body-1'));
    expect(target, findsOneWidget);
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('drag statement')),
    );
    await gesture.moveTo(tester.getCenter(target));
    await tester.pump();
    expect(
      find.byKey(const ValueKey('block-drop-indicator-active')),
      findsOneWidget,
    );

    await gesture.up();
    await tester.pumpAndSettle();

    expect(ws.blocks.map((block) => block.id), ['first', 'inserted', 'second']);
  });

  testWidgets('keeps the insertion target size stable while hovering', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Column(
          children: [
            Draggable<int>(
              data: 7,
              feedback: const Material(child: Text('dragging')),
              child: const Text('drag me'),
            ),
            BlockDropIndicator<int>(
              targetKey: const ValueKey('stable-target'),
              accepts: (_) => true,
              onAccept: (_) {},
              height: 24,
            ),
          ],
        ),
      ),
    );

    final target = find.byKey(const ValueKey('stable-target'));
    final before = tester.getSize(target);
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('drag me')),
    );
    await gesture.moveTo(tester.getCenter(target));
    await tester.pump();

    expect(tester.getSize(target), before);
    await gesture.up();
  });
}
