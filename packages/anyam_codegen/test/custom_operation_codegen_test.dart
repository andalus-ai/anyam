import 'package:anyam_codegen/anyam_codegen.dart';
import 'package:anyam_core/anyam_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('custom operation code generation', () {
    test(
      'expands the selected language template and maps the source block',
      () {
        final program = Program([
          Custom('pulse-block', 'pulse', {'count': NumLit(3)}),
        ]);
        final ops = <String, Op>{
          'pulse': Op((_, __) {}, {'Python': 'pulse({{count}})'}),
        };

        final generated = generateMapped(program, 'Python', ops);

        expect(generated.code, contains('pulse(3)'));
        expect(generated.lines.keys, contains('pulse-block'));
      },
    );

    test('reports an unknown operation with its source block ID', () {
      final program = Program([Custom('unknown-block', 'missing', const {})]);

      expect(
        () => generate(program, 'Python'),
        throwsA(
          isA<CodegenException>()
              .having(
                (error) => error.diagnostic.code,
                'code',
                'unsupported_operation',
              )
              .having(
                (error) => error.diagnostic.blockId,
                'block ID',
                'unknown-block',
              ),
        ),
      );
    });

    test('reports an operation without a template for the target language', () {
      final program = Program([Custom('target-block', 'pulse', const {})]);
      final ops = <String, Op>{
        'pulse': Op((_, __) {}, {'JavaScript': 'pulse()'}),
      };

      expect(
        () => generate(program, 'Python', ops),
        throwsA(
          isA<CodegenException>()
              .having(
                (error) => error.diagnostic.code,
                'code',
                'unsupported_operation',
              )
              .having(
                (error) => error.diagnostic.blockId,
                'block ID',
                'target-block',
              ),
        ),
      );
    });
  });
}
