import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:anyam_design_system/anyam_design_system.dart';

void main() {
  group('BlockPalette', () {
    test('provides a color for every semantic category', () {
      expect(BlockPalette.colors.keys.toSet(), BlockCategory.values.toSet());
      for (final category in BlockCategory.values) {
        expect(BlockPalette.colorFor(category), isA<Color>());
      }
    });
  });

  group('BlockGeometry', () {
    test('exposes consistent positive dimensions', () {
      expect(BlockGeometry.headerHeight, greaterThan(0));
      expect(BlockGeometry.connectorWidth, greaterThan(0));
      expect(BlockGeometry.connectorDepth, greaterThan(0));
      expect(BlockGeometry.cavityIndent, greaterThan(0));
      expect(BlockGeometry.socketGap, greaterThanOrEqualTo(0));
    });
  });

  group('Anyam themes', () {
    test('provides light and dark theme variants', () {
      expect(anyamLightTheme.brightness, Brightness.light);
      expect(anyamDarkTheme.brightness, Brightness.dark);
      expect(anyamTheme, same(anyamLightTheme));
    });
  });
}
