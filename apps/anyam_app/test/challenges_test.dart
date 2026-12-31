import 'package:anyam_app/extensions.dart';
import 'package:anyam_codegen/anyam_codegen.dart';
import 'package:anyam_core/anyam_core.dart';
import 'package:anyam_editor/anyam_editor.dart';
import 'package:anyam_lessons/anyam_lessons.dart';
import 'package:flutter_test/flutter_test.dart';

var _id = 0;
Block b(
  String type, [
  Map<String, String> values = const {},
  List<Block>? body,
]) => Block('${_id++}', type, values, body == null ? const {} : {'body': body});
Block move(Object steps) => b('move', {'steps': '$steps'});
Block turn(int degrees) => b('turn', {'degrees': '$degrees'});
Block repeat(int count, List<Block> body) =>
    b('repeat', {'count': '$count'}, body);

void main() {
  final solutions = {
    'square': [
      repeat(4, [move(100), turn(90)]),
    ],
    'triangle': [
      repeat(3, [move(120), turn(120)]),
    ],
    'two-dashes': [move(40), b('penup'), move(40), b('pendown'), move(40)],
    'rectangle': [
      repeat(2, [move(120), turn(90), move(60), turn(90)]),
    ],
    'hexagon': [
      repeat(6, [move(60), turn(60)]),
    ],
    'dashed-line': [
      repeat(4, [move(20), b('penup'), move(20), b('pendown')]),
    ],
    'stairs': [
      repeat(4, [move(30), turn(90), move(30), turn(-90)]),
    ],
    'spiral': [
      b('set', {'name': 'size', 'value': '20'}),
      repeat(8, [
        move('size'),
        turn(90),
        b('change', {'name': 'size', 'value': '10'}),
      ]),
    ],
  };

  Future<bool> solves(Challenge challenge, List<Block> blocks) async {
    final ws = Workspace(appRegistry());
    // The same engine the app runs.
    final program = ws.registry.compile(blocks);
    final machine = AnyamMachine(
      BytecodeCompiler().compile(program.body),
      ws,
      ops: ws.registry.ops,
    );
    expect(machine.run(), MachineStatus.completed);
    for (final language in targets.keys) {
      expect(
        () => generate(program, language, ws.registry.ops),
        returnsNormally,
        reason: language,
      );
    }
    return challenge.matches([
      for (final (a, c) in ws.lines) ((a.dx, a.dy), (c.dx, c.dy)),
    ]);
  }

  test('every challenge can be solved with the blocks', () async {
    for (final c in challenges) {
      expect(await solves(c, solutions[c.id]!), isTrue, reason: c.title);
    }
  });

  test('a side drawn in two moves counts, a wrong shape does not', () async {
    final halves = [
      repeat(4, [move(50), move(50), turn(90)]),
    ];
    expect(await solves(challenges.first, halves), isTrue);
    expect(await solves(challenges.first, solutions['triangle']!), isFalse);
  });
}
