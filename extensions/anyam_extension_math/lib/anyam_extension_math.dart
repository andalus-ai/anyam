import 'package:anyam_core/anyam_core.dart';

class MathExtension implements AnyamExtension {
  @override
  String get id => 'org.anyam.extension.math';

  @override
  void register(BlockRegistry r) {
    r.register(
      BlockDef(
        'compare',
        '{left} {op} {right}',
        'boolean',
        0xFFB7791F,
        {'left': '1', 'op': '<', 'right': '2'},
        (b, s) => Compare(
          s.input(b, 'left'),
          b.values['op'] == '=' ? '==' : b.values['op']!,
          s.input(b, 'right'),
        ),
        options: {
          'op': ['<', '>', '='],
        },
      ),
    );
    r.register(
      BlockDef(
        'math',
        '{left} {op} {right}',
        'reporter',
        0xFF3F7A5A,
        {'left': '1', 'op': '+', 'right': '2'},
        (b, s) =>
            Binary(s.input(b, 'left'), b.values['op']!, s.input(b, 'right')),
        options: {
          'op': ['+', '-', '*'],
        },
      ),
    );
  }
}
