import 'package:anyam_app/extensions.dart';
import 'package:anyam_codegen/anyam_codegen.dart';
import 'package:anyam_editor/anyam_editor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final registry = appRegistry();
  test('if inside repeat compiles, saves and reopens', () {
    final ws = Workspace(registry);
    ws.drop(ws.create('repeat'), index: 0);
    ws.drop(ws.create('if'), parent: ws.blocks.first.id, index: 0);
    final ifId = ws.blocks.first.slots['body']!.first.id;
    ws.plug(ws.create('compare'), ifId, 'condition');
    final copy = Workspace(registry)..open(ws.encode());
    final code = generate(registry.compile(copy.blocks), 'Python');
    expect(code, contains('    if 1 < 2:\n        pass'));
  });

  test('moving a block down and undoing', () {
    final ws = Workspace(registry);
    ws.drop(ws.create('move'), index: 0);
    ws.drop(ws.create('turn'), index: 1);
    ws.drop(ws.blocks.first, index: 2);
    expect(ws.blocks.map((b) => b.type), ['turn', 'move']);
    ws.undo();
    expect(ws.blocks.map((b) => b.type), ['move', 'turn']);
  });
}
