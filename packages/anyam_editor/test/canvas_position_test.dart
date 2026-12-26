import 'package:flutter_test/flutter_test.dart';
import 'package:anyam_editor/anyam_editor.dart';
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
}
