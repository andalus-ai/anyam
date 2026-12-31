import 'package:anyam_core/anyam_core.dart';
import 'package:anyam_extension_control/anyam_extension_control.dart';
import 'package:anyam_extension_motion/anyam_extension_motion.dart';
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
  final registry = buildRegistry([ControlExtension(), MotionExtension()]);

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

  Block move(String id) => Block(id, 'move', const {'steps': '3'});

  test('repeat runs its body that many times', () {
    final repeat = Block(
      'r',
      'repeat',
      const {'count': '3'},
      {
        'body': [move('a')],
      },
    );
    expect(run([repeat]).$1.log, ['move 3', 'move 3', 'move 3']);
  });

  test('if without a comparison is a compile error', () {
    final block = Block(
      'i',
      'if',
      const {'condition': ''},
      {'body': <Block>[], 'else': <Block>[]},
    );
    expect(() => registry.compile([block]), throwsA(isA<CompileError>()));
  });

  test('a clicked block becomes a handler, not part of Start', () {
    final program = registry.compile([
      Block('c', 'clicked', const {}, {
        'body': [move('a')],
      }),
    ]);
    expect(program.body, isEmpty);
    expect(program.handlers.single.event, 'clicked');
  });
}
