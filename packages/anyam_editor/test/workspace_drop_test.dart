import 'package:flutter_test/flutter_test.dart';
import 'package:anyam_core/anyam_core.dart';
import 'package:anyam_editor/anyam_editor.dart';

BlockDef _def(String type, String shape, {List<String> slots = const []}) =>
    BlockDef(type, type, shape, 0xFF000000, const {}, (_, __) => Object(),
        slots: slots);

void main() {
  late Workspace workspace;

  setUp(() {
    final registry = BlockRegistry()
      ..register(_def('statement', 'stack'))
      ..register(_def('container', 'stack', slots: ['body']))
      ..register(_def('reporter', 'reporter'));
    workspace = Workspace(registry);
  });

  test('moving within a list uses the post-removal insertion index', () {
    final a = Block('a', 'statement', const {});
    final b = Block('b', 'statement', const {});
    final c = Block('c', 'statement', const {});
    workspace.blocks = [a, b, c];

    workspace.drop(a, index: 3);

    expect(workspace.blocks.map((block) => block.id), ['b', 'c', 'a']);
  });

  test('moves a statement into a nested slot exactly once', () {
    final statement = Block('s', 'statement', const {});
    final container =
        Block('p', 'container', const {}, {'body': <Block>[]});
    workspace.blocks = [statement, container];

    workspace.drop(statement, parent: 'p', slot: 'body', index: 0);

    expect(workspace.blocks.map((block) => block.id), ['p']);
    expect(workspace.blocks.single.slots['body']!.map((b) => b.id), ['s']);
  });

  test('clamps out-of-range insertion positions', () {
    final a = Block('a', 'statement', const {});
    final b = Block('b', 'statement', const {});
    workspace.blocks = [a, b];

    workspace.drop(b, index: -20);

    expect(workspace.blocks.map((block) => block.id), ['b', 'a']);
  });

  test('ignores missing destination slots without removing the source', () {
    final statement = Block('s', 'statement', const {});
    final container = Block('p', 'container', const {}, {'body': <Block>[]});
    workspace.blocks = [statement, container];

    workspace.drop(statement, parent: 'p', slot: 'missing', index: 0);

    expect(workspace.blocks.map((block) => block.id), ['s', 'p']);
    expect(workspace.blocks.last.slots['body'], isEmpty);
  });

  test('moves a selected group together as one undoable edit', () {
    final a = Block('a', 'statement', const {}).place((32, 48));
    final b = Block('b', 'statement', const {}).place((96, 112));
    workspace.blocks = [a, b];

    workspace.floatSelected(a, 56, 32, ['a', 'b']);

    expect(workspace.blocks, hasLength(2));
    expect(workspace.blocks.first.at, (56.0, 32.0));
    expect(workspace.blocks.last.at, (120.0, 96.0));

    workspace.undo();
    expect(workspace.blocks.map((block) => block.id), ['a', 'b']);
    expect(workspace.blocks.map((block) => block.at), [
      (32.0, 48.0),
      (96.0, 112.0),
    ]);
  });

  test('nudges floating blocks together and restores them with one undo', () {
    final a = Block('a', 'statement', const {}).place((8, 12));
    final b = Block('b', 'statement', const {}).place((32, 48));
    final nested = Block('nested', 'statement', const {});
    final parent = Block('parent', 'container', const {}, {'body': [nested]}).place((64, 72));
    workspace.blocks = [a, b, parent];

    workspace.moveFloatingBlocks(['a', 'b', 'nested'], 16, -20);

    expect(workspace.blocks.map((block) => block.at), [
      (24.0, 0.0),
      (48.0, 28.0),
      (64.0, 72.0),
    ]);
    workspace.undo();
    expect(workspace.blocks.map((block) => block.at), [
      (8.0, 12.0),
      (32.0, 48.0),
      (64.0, 72.0),
    ]);
  });

  test('snaps a dragged anchor to nearest block edge and center', () {
    final result = snapCanvasPosition(
      const Offset(101, 53),
      [const Rect.fromLTWH(80, 40, 32, 24)],
    );
    expect(result.position, const Offset(112, 52));
    expect(result.verticalGuide, 112);
    expect(result.horizontalGuide, 52);
  });

  test('does not snap when all alignment targets are outside threshold', () {
    final result = snapCanvasPosition(
      const Offset(101, 53),
      [const Rect.fromLTWH(20, 20, 32, 24)],
    );
    expect(result.position, const Offset(101, 53));
    expect(result.verticalGuide, isNull);
    expect(result.horizontalGuide, isNull);
  });

  test('does not create history for a nudge with no matching floating blocks', () {
    workspace.blocks = [Block('a', 'statement', const {})];
    workspace.moveFloatingBlocks(['missing'], 1, 0);
    workspace.undo();
    expect(workspace.blocks.single.id, 'a');
  });

  test('removes a multi-selection as one undoable edit', () {
    final a = Block('a', 'statement', const {});
    final b = Block('b', 'statement', const {});
    final c = Block('c', 'statement', const {});
    workspace.blocks = [a, b, c];

    workspace.removeMany(['a', 'c']);
    expect(workspace.blocks.map((block) => block.id), ['b']);

    workspace.undo();
    expect(workspace.blocks.map((block) => block.id), ['a', 'b', 'c']);
  });

  test('does not accept value blocks in statement gaps', () {
    final reporter = Block('r', 'reporter', const {});
    workspace.blocks = [reporter];

    workspace.drop(reporter, index: 0);

    expect(workspace.blocks.map((block) => block.id), ['r']);
  });

  test('prevents dropping a container into its own descendant', () {
    final child = Block('child', 'container', const {}, {'body': <Block>[]});
    final parent = Block('parent', 'container', const {}, {
      'body': [child],
    });
    workspace.blocks = [parent];

    workspace.drop(parent, parent: 'child', slot: 'body', index: 0);

    expect(workspace.blocks.single.id, 'parent');
    expect(workspace.blocks.single.slots['body']!.single.id, 'child');
  });
}
