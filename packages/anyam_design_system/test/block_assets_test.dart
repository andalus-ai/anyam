import 'package:flutter_test/flutter_test.dart';
import 'package:anyam_design_system/anyam_design_system.dart';

void main() {
  group('BlockAssetCatalog', () {
    test('resolves every built-in block icon', () {
      for (final id in [
        'move',
        'turn',
        'square',
        'repeat',
        'if',
        'say',
        'compare',
        'math',
        'set',
        'change',
        'penup',
        'pendown',
      ]) {
        expect(BlockAssetCatalog.iconFor(id), isNotNull, reason: id);
      }
    });

    test('returns null for extension-owned block IDs', () {
      expect(BlockAssetCatalog.iconFor('extension.custom'), isNull);
    });

    test('resolves the supported shape families', () {
      for (final id in ['stack', 'cavity', 'reporter', 'boolean']) {
        expect(BlockAssetCatalog.shapeFor(id), isNotNull, reason: id);
      }
      expect(BlockAssetCatalog.shapeFor('unknown'), isNull);
    });
  });
}
