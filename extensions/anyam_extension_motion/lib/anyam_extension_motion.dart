import 'package:anyam_core/anyam_core.dart';

class MotionExtension implements AnyamExtension {
  @override
  String get id => 'org.anyam.extension.motion';

  @override
  void register(BlockRegistry r) {
    r.register(
      BlockDef('move', 'Move {steps} steps', 'stack', 0xFF2F5D8C, {
        'steps': '100',
      }, (b, s) => Move(b.id, s.input(b, 'steps'))),
    );
    r.register(
      BlockDef('turn', 'Turn right {degrees} degrees', 'stack', 0xFF2F5D8C, {
        'degrees': '90',
      }, (b, s) => Turn(b.id, s.input(b, 'degrees'))),
    );
    r.register(
      BlockDef(
        'square',
        'Draw square of {size}',
        'stack',
        0xFF7A4E9C,
        {'size': '80'},
        (b, s) => Repeat(b.id, NumLit(4), [
          Move(b.id, s.input(b, 'size')),
          Turn(b.id, NumLit(90)),
        ]),
      ),
    );
  }
}
