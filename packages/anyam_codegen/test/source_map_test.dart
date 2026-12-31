import 'package:anyam_codegen/anyam_codegen.dart';
import 'package:anyam_core/anyam_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('maps blocks to generated lines in every language', () {
    final program = Program([
      Repeat('r', NumLit(2), [Move('m', NumLit(10))]),
    ]);
    for (final language in targets.keys) {
      final out = generateMapped(program, language);
      final lines = out.code.split('\n');
      // A target may emit several lines per block; the map gives the first.
      expect(lines.skip(out.lines['m']!.single).take(3).join(), contains('10'));
      expect(out.code, isNot(contains('\u0001')));
    }
  });
}
