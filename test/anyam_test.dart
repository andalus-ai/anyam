import 'package:anyam/core/codegen.dart';
import 'package:anyam/state/workspace.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('if inside repeat compiles, saves and reopens', () {
    final ws = Workspace();
    ws.drop(ws.create('repeat'), index: 0);
    ws.drop(ws.create('if'), parent: ws.blocks.first.id, index: 0);
    final ifId = ws.blocks.first.slots['body']!.first.id;
    ws.plug(ws.create('compare'), ifId, 'condition');
    final copy = Workspace()..open(ws.encode());
    final code = generate(registry.compile(copy.blocks), 'Python');
    expect(code, contains('    if 1 < 2:\n        pass'));
  });

  test('moving a block down and undoing', () {
    final ws = Workspace();
    ws.drop(ws.create('move'), index: 0);
    ws.drop(ws.create('turn'), index: 1);
    ws.drop(ws.blocks.first, index: 2);
    expect(ws.blocks.map((b) => b.type), ['turn', 'move']);
    ws.undo();
    expect(ws.blocks.map((b) => b.type), ['move', 'turn']);
  });
}
