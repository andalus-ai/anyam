import 'package:flutter_test/flutter_test.dart';
import 'package:anyam_design_system/anyam_design_system.dart';

void main() {
  group('BlockLayoutMetrics', () {
    test('provides the canonical dimensions used by block surfaces', () {
      const metrics = BlockLayoutMetrics.standard;
      expect(metrics.headerHeight, 48);
      expect(metrics.cavityContentInset, 22);
      expect(metrics.cavityBottomSpacing, 16);
      expect(metrics.notchDepth, 5);
    });

    test('allows an explicit metric set for future layout variants', () {
      const metrics = BlockLayoutMetrics(
        headerHeight: 52,
        cavityContentInset: 24,
        cavityBottomSpacing: 18,
      );
      expect(metrics.headerHeight, 52);
      expect(metrics.cavityContentInset, 24);
      expect(metrics.cavityBottomSpacing, 18);
      expect(metrics.notchDepth, 5);
    });
  });
}
