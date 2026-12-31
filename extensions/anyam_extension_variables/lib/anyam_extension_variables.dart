import 'package:anyam_core/anyam_core.dart';

class VariablesExtension implements AnyamExtension {
  @override
  String get id => 'org.anyam.extension.variables';

  @override
  void register(BlockRegistry r) {
    r.register(
      BlockDef(
        'set',
        'Set {name} to {value}',
        'stack',
        0xFF3F7A5A,
        {'name': 'size', 'value': '20'},
        (b, s) {
          final value = s.input(b, 'value');
          final name = s.name(b.values['name']!);
          s.variables.add(name);
          return Assign(b.id, name, value, add: false);
        },
      ),
    );
    r.register(
      BlockDef(
        'change',
        'Change {name} by {value}',
        'stack',
        0xFF3F7A5A,
        {'name': 'size', 'value': '10'},
        (b, s) {
          final target = s.input(b, 'name');
          if (target is! VarRef) throw CompileError('Change needs a variable.');
          return Assign(b.id, target.name, s.input(b, 'value'), add: true);
        },
      ),
    );
  }
}
