import 'package:anyam_codegen/anyam_codegen.dart';
import 'package:anyam_core/anyam_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('target feature validation', () {
    const target = Target(
      {'program': '{{body}}'},
      '  ',
      supportedFeatures: {CodegenFeature.movement},
    );

    test('collects unsupported nested features before rendering', () {
      final program = Program([
        Move('move-1', NumLit(2)),
        Repeat('repeat-1', NumLit(3), [
          Assign('set-1', 'score', NumLit(1), add: false),
          If('if-1', Compare(NumLit(1), '<', NumLit(2)), [
            Assign('set-2', 'score', NumLit(1), add: true),
          ], const []),
        ]),
      ]);

      final diagnostics = validateTargetFeatures(program, target, 'Example');

      expect(diagnostics.map((d) => d.blockId), [
        'repeat-1',
        'set-1',
        'if-1',
        'set-2',
      ]);
      expect(diagnostics.every((d) => d.code == 'unsupported_feature'), isTrue);
    });

    test(
      'generation throws all feature diagnostics before template lookup',
      () {
        final program = Program([
          Repeat('repeat-1', NumLit(2), const []),
          Assign('set-1', 'score', NumLit(1), add: false),
        ]);
        final previous = Map<String, Target>.from(targets);
        try {
          targets['Example'] = target;
          expect(
            () => generate(program, 'Example'),
            throwsA(
              isA<CodegenException>().having(
                (error) => error.diagnostics.length,
                'diagnostic count',
                2,
              ),
            ),
          );
        } finally {
          targets
            ..clear()
            ..addAll(previous);
        }
      },
    );

    test('legacy targets without declarations remain unchecked', () {
      const legacy = Target({'program': '{{body}}'}, '  ');
      expect(
        validateTargetFeatures(
          Program([Move('move-1', NumLit(1))]),
          legacy,
          'Legacy',
        ),
        isEmpty,
      );
    });

    test('reports unsupported event handlers', () {
      const noEvents = Target(
        {'program': '{{body}}'},
        '  ',
        supportedFeatures: {CodegenFeature.customOperations},
      );
      final diagnostics = validateTargetFeatures(
        Program(const [], [EventHandler('event-1', 'click', const [])]),
        noEvents,
        'Example',
      );
      expect(diagnostics.single.code, 'unsupported_feature');
      expect(diagnostics.single.blockId, 'event-1');
    });
  });
}
