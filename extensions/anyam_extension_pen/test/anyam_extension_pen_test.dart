import 'package:anyam_codegen/anyam_codegen.dart';
import 'package:anyam_core/anyam_core.dart';
import 'package:anyam_extension_pen/anyam_extension_pen.dart';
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
  final registry = buildRegistry([PenExtension()]);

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

  test('pen up and pen down set the turtle state', () {
    expect(run([Block('a', 'penup', const {})]).$1.state['pen'], false);
    expect(run([Block('b', 'pendown', const {})]).$1.state['pen'], true);
  });

  test('exports to every language', () {
    final program = registry.compile([Block('a', 'penup', const {})]);
    String code(String language) => generate(program, language, registry.ops);
    expect(code('Python'), contains('turtle.penup()'));
    expect(code('JavaScript'), contains('turtle.penDown = false;'));
    expect(code('Dart'), contains('turtle.penDown = false;'));
    expect(code('Flutter'), contains('runtime.turtle.penDown = false;'));
  });
}
