// Writes one exported program per language so CI can compile them.
import 'dart:io';

import 'package:anyam_app/extensions.dart';
import 'package:anyam_codegen/anyam_codegen.dart';
import 'package:anyam_core/anyam_core.dart';

void main(List<String> args) {
  final out = args.single;
  final registry = appRegistry();
  Block say(String id, String value) => Block(id, 'say', {'value': value});
  final program = registry.compile([
    Block('s', 'set', const {'name': 'size', 'value': '20'}),
    Block('u', 'penup', const {}),
    Block('m', 'move', const {'steps': 'size'}),
    Block('d', 'pendown', const {}),
    Block('r', 'repeat', const {'count': '2'}, {
      'body': [say('a', 'size')]
    }),
    Block('c', 'clicked', const {}, {
      'body': [say('b', '2')]
    }),
  ]);
  Directory('$out/bin').createSync(recursive: true);
  const files = {
    'Flutter': 'lib/main.dart',
    'Dart': 'bin/program.dart',
    'JavaScript': 'main.js',
    'Python': 'main.py',
  };
  for (final MapEntry(key: language, value: path) in files.entries) {
    File('$out/$path')
        .writeAsStringSync(generate(
        // The Flutter target has no event handlers yet and rejects them.
        language == 'Flutter' ? Program(program.body) : program,
        language,
        registry.ops));
  }
}
