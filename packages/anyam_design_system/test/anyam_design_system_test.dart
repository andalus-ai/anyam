import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:anyam_design_system/anyam_design_system.dart';

void main() {
  group('ShapeRegistry', () {
    test('registers all built-in shape families', () {
      expect(shapeRegistry.all.map((shape) => shape.id).toSet(),
          {'hat', 'stack', 'cavity', 'reporter', 'boolean'});
      expect(shapeRegistry['stack'].kind, BlockShapeKind.statement);
      expect(shapeRegistry['cavity'].kind,
          BlockShapeKind.statementContainer);
      expect(shapeRegistry['reporter'].kind, BlockShapeKind.reporter);
      expect(shapeRegistry['boolean'].kind, BlockShapeKind.boolean);
    });

    test('rejects empty and duplicate shape IDs', () {
      final registry = ShapeRegistry();
      expect(
        () => registry.register(BlockShape(
          id: ' ',
          kind: BlockShapeKind.statement,
          buildPath: (_) => Path(),
        )),
        throwsArgumentError,
      );
      final shape = BlockShape(
        id: 'custom',
        kind: BlockShapeKind.reporter,
        buildPath: _emptyPath,
      );
      registry.register(shape);
      expect(() => registry.register(shape), throwsStateError);
    });

    test('unknown shape IDs fail with a useful message', () {
      expect(() => shapeRegistry['missing'],
          throwsA(isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('Unknown block shape: missing'),
          )));
    });

    test('every built-in shape builds drawable geometry', () {
      for (final shape in shapeRegistry.all) {
        final path = shape.buildPath(const Size(160, 100));
        expect(path.computeMetrics().isNotEmpty, isTrue,
            reason: 'Shape ${shape.id} should produce drawable geometry.');
      }
    });

    test('legacy shapes map remains available', () {
      expect(shapes.keys, containsAll(shapeRegistry.all.map((s) => s.id)));
    });
  });
}

Path _emptyPath(Size size) => Path();
