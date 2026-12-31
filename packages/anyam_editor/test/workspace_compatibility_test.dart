import 'dart:convert';
import 'dart:io';

import 'package:anyam_core/anyam_core.dart';
import 'package:anyam_editor/anyam_editor.dart';
import 'package:anyam_extension_control/anyam_extension_control.dart';
import 'package:anyam_extension_looks/anyam_extension_looks.dart';
import 'package:anyam_extension_math/anyam_extension_math.dart';
import 'package:anyam_extension_motion/anyam_extension_motion.dart';
import 'package:anyam_extension_variables/anyam_extension_variables.dart';
import 'package:flutter_test/flutter_test.dart';

// Saved projects must keep opening. Do not edit the fixtures to make this pass.
void main() {
  Workspace workspace() => Workspace(
    buildRegistry([
      MotionExtension(),
      ControlExtension(),
      MathExtension(),
      VariablesExtension(),
      LooksExtension(),
    ]),
  );
  String fixture(String name) => File('test/fixtures/$name').readAsStringSync();

  test('a version 2 project round-trips exactly', () {
    final raw = fixture('workspace_v2.json');
    final ws = workspace()..open(raw);
    expect(ws.error, isNull);
    expect(ws.encode(), jsonEncode(jsonDecode(raw)));
    expect((workspace()..open(ws.encode())).encode(), ws.encode());
  });

  test('a version 1 project gains ids and keeps its comparison', () {
    final ws = workspace()..open(fixture('workspace_v1.json'));
    expect(ws.error, isNull);
    final test = ws.blocks.last.slots['body']!.single;
    expect(test.inputs['condition']!.values, {
      'left': 'size',
      'op': '>',
      'right': '25',
    });
    expect(test.values.containsKey('left'), isFalse);
    expect(() => ws.registry.compile(ws.blocks), returnsNormally);
    expect((workspace()..open(ws.encode())).encode(), ws.encode());
  });

  test('a project that cannot be read leaves the workspace alone', () {
    final ws = workspace()..open(fixture('workspace_v2.json'));
    final before = ws.encode();
    for (final bad in [
      'not json',
      for (final block in [
        '"type":"move","values":{"steps":100}',
        '"type":"compare","values":{"op":"!="},"at":[0,0]',
        '"type":"compare"',
        '"type":"move","at":[1]',
        '"type":"repeat","slots":{"body":[{"id":"y","type":"math"}]}',
        '"type":"move","inputs":{"steps":{"id":"y","type":"move"}}',
      ])
        '{"version":2,"blocks":[{"id":"x",$block}]}',
      '{"version":99,"blocks":[]}',
      '{"version":2,"blocks":[{"id":"x","type":"nope"}]}',
      '{"version":2,"blocks":[{"id":"x","type":"move"},{"id":"x","type":"move"}]}',
    ]) {
      ws.open(bad);
      expect(ws.error, isNotNull, reason: bad);
      expect(ws.encode(), before, reason: bad);
    }
  });
}
