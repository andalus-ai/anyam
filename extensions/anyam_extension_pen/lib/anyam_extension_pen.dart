import 'package:anyam_core/anyam_core.dart';

class PenExtension implements AnyamExtension {
  @override
  String get id => 'org.anyam.extension.pen';

  @override
  void register(BlockRegistry r) {
    for (final down in [false, true]) {
      final id = down ? 'pendown' : 'penup';
      r.registerOperation(
        id,
        Op((t, _) => t.state['pen'] = down, {
          'Python': 'turtle.$id()',
          'JavaScript': 'turtle.penDown = $down;',
          'Dart': 'turtle.penDown = $down;',
          'Flutter': 'runtime.turtle.penDown = $down;',
        }),
      );
      r.register(
        BlockDef(
          id,
          down ? 'Pen down' : 'Pen up',
          'stack',
          0xFF455A64,
          const {},
          (b, s) => Custom(b.id, id, const {}),
        ),
      );
    }
  }
}
