import 'package:anyam_codegen/anyam_codegen.dart';
import 'package:anyam_core/anyam_core.dart';
import 'package:anyam_extension_looks/anyam_extension_looks.dart';
import 'package:flutter_test/flutter_test.dart';

class _Turtle implements Turtle {
  final log = <String>[];
  @override
  final state = <String, Object>{};
  @override
  void move(num steps) => log.add('move $steps');
  @override
  void turn(num degrees) => log.add('turn $degrees');
  @override
  void say(String text) => log.add('say $text');
}

void main() {
  final registry = buildRegistry([LooksExtension()]);

  (_Turtle, AnyamMachine) run(List<Block> blocks) {
    final turtle = _Turtle();
    final machine = AnyamMachine(
      BytecodeCompiler().compile(registry.compile(blocks).body),
      turtle,
      ops: registry.ops,
    );
    expect(machine.run(), MachineStatus.completed);
    return (turtle, machine);
  }

  test('say reaches the host and every export', () {
    final blocks = [
      Block('a', 'say', const {'value': '7'}),
    ];
    expect(run(blocks).$1.log, ['say 7']);
    final program = registry.compile(blocks);
    String code(String language) => generate(program, language, registry.ops);
    expect(code('Python'), contains('print(7)'));
    expect(code('JavaScript'), contains('console.log(7);'));
    expect(code('Dart'), contains('print(7);'));
    expect(code('Flutter'), contains('debugPrint((7).toString());'));
  });
}
