import 'package:anyam_codegen/anyam_codegen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TargetRegistry', () {
    test('registers and resolves named targets', () {
      final registry = TargetRegistry();
      const target = Target({'program': '{{body}}'}, '  ');

      registry.register('Example', target);

      expect(registry.contains('Example'), isTrue);
      expect(registry.resolve('Example'), same(target));
      expect(registry.names, contains('Example'));
    });

    test('rejects blank and duplicate target names', () {
      final registry = TargetRegistry();
      const target = Target({}, '');

      expect(() => registry.register(' ', target), throwsArgumentError);
      registry.register('Example', target);
      expect(
        () => registry.register('Example', target),
        throwsA(isA<StateError>()),
      );
    });

    test('reports an actionable diagnostic for unknown targets', () {
      final registry = TargetRegistry();

      expect(
        () => registry.resolve('Missing'),
        throwsA(
          isA<CodegenException>().having(
            (error) => error.diagnostic.code,
            'diagnostic code',
            'unknown_target',
          ),
        ),
      );
    });
  });
}
