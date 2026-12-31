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
    Block(
      'r',
      'repeat',
      const {'count': '2'},
      {
        'body': [say('a', 'size')],
      },
    ),
    Block('c', 'clicked', const {}, {
      'body': [say('b', '2')],
    }),
  ]);
  Directory('$out/bin').createSync(recursive: true);
  Directory('$out/test').createSync(recursive: true);
  File('$out/test/click_test.dart').writeAsStringSync(_clickTest);
  const files = {
    'Flutter': 'lib/main.dart',
    'Dart': 'bin/program.dart',
    'JavaScript': 'main.js',
    'Python': 'main.py',
  };
  for (final MapEntry(key: language, value: path) in files.entries) {
    File(
      '$out/$path',
    ).writeAsStringSync(generate(program, language, registry.ops));
  }
}

/// Runs inside the exported app: block `b` is the click script.
const _clickTest = '''
import 'package:export_check/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a stage tap runs the click script after Run', (t) async {
    t.view.physicalSize = const Size(1000, 1800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const AnyamProgram());

    Future<void> tap(Finder target) async {
      await t.tap(target);
      for (var i = 0; i < 30; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    // The trace list builds rows lazily, so count entries, not visible text.
    int entries() => t
        .widget<ListView>(find.byType(ListView).last)
        .childrenDelegate
        .estimatedChildCount!;

    await tap(find.byKey(const Key('stage')));
    expect(entries(), 0);
    await tap(find.text('Run'));
    final afterRun = entries();
    expect(afterRun, greaterThan(0));
    await tap(find.byKey(const Key('stage')));
    expect(entries(), afterRun + 1);
  });
}
''';
