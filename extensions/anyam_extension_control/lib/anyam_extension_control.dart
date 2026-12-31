import 'package:anyam_core/anyam_core.dart';

class ControlExtension implements AnyamExtension {
  @override
  String get id => 'org.anyam.extension.control';

  @override
  void register(BlockRegistry r) {
    r.register(
      BlockDef(
        'clicked',
        'When stage clicked',
        'hat',
        0xFFB7791F,
        const {},
        (b, s) => EventHandler(b.id, 'clicked', s.lower(b.slots['body']!)),
        slots: ['body'],
      ),
    );
    r.register(
      BlockDef(
        'repeat',
        'Repeat {count} times',
        'cavity',
        0xFF9C3D54,
        {'count': '4'},
        (b, s) => Repeat(b.id, s.input(b, 'count'), s.lower(b.slots['body']!)),
        slots: ['body'],
      ),
    );
    r.register(
      BlockDef(
        'if',
        'If {condition}',
        'cavity',
        0xFF9C3D54,
        {'condition': ''},
        (b, s) => If(
          b.id,
          s.condition(b, 'condition'),
          s.lower(b.slots['body']!),
          s.lower(b.slots['else']!),
        ),
        slots: ['body', 'else'],
      ),
    );
  }
}
