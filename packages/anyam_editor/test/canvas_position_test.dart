import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:anyam_editor/src/editor_panel.dart';

void main() {
  group('snapCanvasCoordinate', () {
    test('snaps coordinates within the grid threshold', () {
      expect(snapCanvasCoordinate(51), 48);
      expect(snapCanvasCoordinate(54), 48);
    });

    test('preserves intentional free placement away from the grid', () {
      expect(snapCanvasCoordinate(57), 57);
    });

    test('supports coordinates before the first grid line', () {
      expect(snapCanvasCoordinate(5), 0);
      expect(snapCanvasCoordinate(9), 9);
    });
  });

  group('canvasScenePosition', () {
    test('maps viewport coordinates through zoom and pan', () {
      final transform = TransformationController(
        Matrix4.identity()
          ..translate(120.0, 80.0)
          ..scale(2.0),
      );

      expect(
        canvasScenePosition(transform, const Offset(220, 180)),
        const Offset(50, 50),
      );

      transform.dispose();
    });
  });

  group('canvasFitTransform', () {
    test('fits the complete scene inside the viewport', () {
      final transform = canvasFitTransform(const Size(800, 600));
      final topLeft = MatrixUtils.transformPoint(transform, Offset.zero);
      final bottomRight = MatrixUtils.transformPoint(
        transform,
        const Offset(1600, 1200),
      );

      // Height limits the scale, so the spare width is split between both sides.
      expect(topLeft.dx, closeTo((800 - 1600 * (568 / 1200)) / 2, 0.001));
      expect(topLeft.dy, closeTo(16, 0.001));
      expect(bottomRight.dx, lessThanOrEqualTo(784.001));
      expect(bottomRight.dy, lessThanOrEqualTo(584.001));
    });
  });
}
