import 'package:anyam_codegen/anyam_codegen.dart';
import 'package:anyam_core/anyam_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final program = Program([
    Move('move-forward', NumLit(12)),
    Turn('turn-right', NumLit(90)),
  ]);

  group('built-in code generation output goldens', () {
    test('Python output matches the golden source', () {
      expect(
        generate(program, 'Python'),
        'import turtle\n'
        '\n'
        '\n'
        'turtle.forward(12)\n'
        'turtle.right(90)\n'
        'turtle.done()\n',
      );
    });

    test('JavaScript output matches the golden source', () {
      final code = generate(program, 'JavaScript');
      expect(
        code,
        startsWith('\nconst turtle = {\n'
            '  x: 0, y: 0, heading: 0,\n'),
      );
      expect(
        code,
        contains('};\n\n\nturtle.move(12);\nturtle.turn(90);\n'),
      );
    });

    test('Dart output includes the golden program body', () {
      final code = generate(program, 'Dart');
      expect(code, contains('void main() {\n  final turtle = Turtle();\n'));
      expect(
        code,
        contains('  turtle.move(12);\n  turtle.turn(90);\n'),
      );
      expect(code, endsWith('\n}\n'));
    });
  });

  group('code generation determinism', () {
    for (final language in ['Dart', 'Python', 'JavaScript']) {
      test('$language output is byte-for-byte stable', () {
        final first = generateMapped(program, language);
        final second = generateMapped(program, language);

        expect(second.code, first.code);
        expect(second.lines, first.lines);
        expect(first.lines.keys, containsAll(['move-forward', 'turn-right']));
      });
    }
  });
}
