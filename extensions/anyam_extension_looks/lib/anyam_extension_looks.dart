import 'package:anyam_core/anyam_core.dart';

/// Adds a brand-new instruction without changing the core.
class LooksExtension implements AnyamExtension {
  @override
  String get id => 'org.anyam.extension.looks';

  @override
  void register(BlockRegistry r) {
    r.registerOperation(
      'say',
      Op((t, args) => t.say('${args['value']}'), const {
        'Python': 'print({{value}})',
        'JavaScript': 'console.log({{value}});',
        'Dart': 'print({{value}});',
        'Flutter': 'debugPrint(({{value}}).toString());',
      }),
    );
    r.register(
      BlockDef('say', 'Say {value}', 'stack', 0xFF00796B, {
        'value': '1',
      }, (b, s) => Custom(b.id, 'say', {'value': s.input(b, 'value')})),
    );
  }
}
