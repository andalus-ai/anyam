import 'package:anyam_core/anyam_core.dart';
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
  final registry = buildRegistry([MotionExtension()]);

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

  test('square draws four equal sides', () {
    final log =
        run([
          Block('a', 'square', const {'size': '10'}),
        ]).$1.log;
    expect(log, [
      for (var i = 0; i < 4; i++) ...['move 10', 'turn 90'],
    ]);
  });

  test('turn accepts a negative angle', () {
    expect(
      run([
        Block('a', 'turn', const {'degrees': '-90'}),
      ]).$1.log,
      ['turn -90'],
    );
  });
}
