import 'package:anyam_core/anyam_core.dart';
import 'package:anyam_extension_variables/anyam_extension_variables.dart';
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
  final registry = buildRegistry([VariablesExtension()]);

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

  test('set then change updates the variable', () {
    final machine =
        run([
          Block('a', 'set', {'name': 'size', 'value': '5'}),
          Block('b', 'change', {'name': 'size', 'value': '2'}),
        ]).$2;
    expect(machine.variables['size'], 7);
  });

  test('using a variable before setting it is a compile error', () {
    expect(
      () => registry.compile([
        Block('a', 'change', const {'name': 'x', 'value': '1'}),
      ]),
      throwsA(isA<CompileError>()),
    );
  });
}
