import 'dart:convert';

import 'package:anyam_app/extensions.dart';
import 'package:anyam_core/anyam_core.dart';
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

  test('block ids survive save and reopen, including nested blocks', () {
    final ws = Workspace(registry);
    final repeat = ws.create('repeat');
    final conditional = ws.create('if');
    final comparison = ws.create('compare');
    ws.drop(repeat, index: 0);
    ws.drop(conditional, parent: repeat.id, index: 0);
    ws.plug(comparison, conditional.id, 'condition');

    final reopened = Workspace(registry)..open(ws.encode());
    expect(reopened.error, isNull);
    final restoredRepeat = reopened.blocks.single;
    final restoredIf = restoredRepeat.slots['body']!.single;
    final restoredCompare = restoredIf.inputs['condition']!;
    expect(restoredRepeat.id, repeat.id);
    expect(restoredIf.id, conditional.id);
    expect(restoredCompare.id, comparison.id);
    expect(reopened.create('move').id, isNot(repeat.id));
  });

  test('version 1 projects migrate and receive persistent ids', () {
    final ws = Workspace(registry);
    ws.open(jsonEncode({
      'version': 1,
      'blocks': [
        {
          'type': 'repeat',
          'values': {'count': '3'},
          'slots': {
            'body': [
              {'type': 'move', 'values': {'steps': '10'}}
            ]
          }
        }
      ]
    }));
    expect(ws.error, isNull);
    final firstId = ws.blocks.single.id;
    final nestedId = ws.blocks.single.slots['body']!.single.id;
    expect(firstId, isNotEmpty);
    expect(nestedId, isNotEmpty);

    final migrated = jsonDecode(ws.encode()) as Map<String, dynamic>;
    expect(migrated['version'], workspaceSchemaVersion);
    expect(migrated['blocks'][0]['id'], firstId);
    expect(migrated['blocks'][0]['slots']['body'][0]['id'], nestedId);

    final reopened = Workspace(registry)..open(ws.encode());
    expect(reopened.blocks.single.id, firstId);
    expect(reopened.blocks.single.slots['body']!.single.id, nestedId);
  });

  test('rejects unsupported versions and duplicate block ids', () {
    final ws = Workspace(registry);
    ws.open('{"version":99,"blocks":[]}');
    expect(ws.error, contains('Unsupported workspace schema version'));

    ws.open('{"version":2,"blocks":['
        '{"id":"same","type":"move","values":{}},'
        '{"id":"same","type":"turn","values":{}}]}');
    expect(ws.error, contains('Duplicate block id'));
  });
  test('compile diagnostics identify the offending block', () async {
    final ws = Workspace(registry);
    final set = ws.create('set');
    ws.drop(set, index: 0);
    ws.edit(set.id, 'name', 'not valid');
    await ws.run();
    expect(ws.error, contains('not a variable name'));
    expect(ws.diagnostic?.code, 'compile_error');
    expect(ws.diagnostic?.blockId, set.id);
  });

  test('IR statements retain block ids for source mapping', () {
    final ws = Workspace(registry);
    final move = ws.create('move');
    ws.drop(move, index: 0);
    final json = registry.compile(ws.blocks).toJson();
    final statement = (json['onStart'] as List).single as Map;
    expect(statement['blockId'], move.id);
  });
  test('runtime step limit reports the source block', () async {
    final ws = Workspace(registry);
    final interpreter = Interpreter(ws, (_) async => true);
    final completed = await interpreter.run([
      Repeat('repeat-loop', NumLit(6000), const [])
    ]);
    expect(completed, isFalse);
    expect(interpreter.diagnostic?.code, 'step_limit_exceeded');
    expect(interpreter.diagnostic?.blockId, 'repeat-loop');
    expect(interpreter.stepsExecuted, 5000);
  });

  test('missing extension operation reports runtime block and step', () async {
    final ws = Workspace(registry);
    final interpreter = Interpreter(ws, (_) async => true);
    final completed = await interpreter.run([
      Custom('extension-block-1', 'missing-op', const {})
    ]);
    expect(completed, isFalse);
    expect(interpreter.diagnostic?.code, 'unknown_runtime_operation');
    expect(interpreter.diagnostic?.blockId, 'extension-block-1');
    expect(interpreter.diagnostic?.step, 1);
  });

  test('interpreter exposes ordered block trace events', () async {
    final ws = Workspace(registry);
    final interpreter = Interpreter(ws, (_) async => true);
    final completed = await interpreter.run([
      Move('move-a', NumLit(10)),
      Turn('turn-b', NumLit(90)),
    ]);
    expect(completed, isTrue);
    expect(interpreter.trace.map((event) => event.blockId),
        ['move-a', 'turn-b']);
    expect(interpreter.trace.map((event) => event.step), [1, 2]);
  });

  test('workspace enforces connector compatibility outside drag gestures', () {
    final ws = Workspace(registry);
    final move = ws.create('move');
    final conditional = ws.create('if');
    final comparison = ws.create('compare');
    ws.drop(move, index: 0);
    ws.drop(conditional, index: 1);

    expect(ws.canPlug(comparison, move.id, 'steps'), isFalse);
    ws.plug(comparison, move.id, 'steps');
    expect(ws.blocks.first.inputs, isEmpty);

    expect(ws.canPlug(comparison, conditional.id, 'condition'), isTrue);
    ws.plug(comparison, conditional.id, 'condition');
    expect(ws.blocks[1].inputs['condition']?.id, comparison.id);
  });

}
