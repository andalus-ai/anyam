import 'package:anyam_core/anyam_core.dart';
import 'package:anyam_extension_math/anyam_extension_math.dart';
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
  final registry = buildRegistry([MathExtension(), MotionExtension()]);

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

  test('a math block feeds a number input', () {
    final sum = Block('m', 'math', const {
      'left': '2',
      'op': '*',
      'right': '8',
    });
    final move = Block(
      'a',
      'move',
      const {'steps': '1'},
      const {},
      {'steps': sum},
    );
    expect(run([move]).$1.log, ['move 16']);
  });
}
