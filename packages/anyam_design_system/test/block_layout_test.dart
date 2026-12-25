import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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

    test('defines interaction dimensions alongside visual dimensions', () {
      const metrics = BlockLayoutMetrics.standard;
      expect(metrics.socketHitSlop, 4);
      expect(metrics.socketGap, 6);
      expect(metrics.stackGap, 7);
      expect(metrics.dropTargetHeight, 24);
      expect(metrics.activeDropTargetHeight, 32);
    });
  });

  group('BlockLayoutGeometry', () {
    const geometry = BlockLayoutGeometry(
      size: Size(180, 140),
      hasCavity: true,
    );

    test('derives header and cavity regions from shared metrics', () {
      expect(geometry.headerRect, const Rect.fromLTWH(0, 0, 180, 48));
      expect(geometry.cavityRect, const Rect.fromLTWH(22, 48, 158, 76));
      expect(geometry.cavityContentOrigin, const Offset(22, 48));
    });

    test('classifies pointer positions in header, cavity, and outside', () {
      expect(geometry.hitTest(const Offset(10, 20)), BlockHitRegion.header);
      expect(geometry.hitTest(const Offset(30, 60)), BlockHitRegion.cavity);
      expect(geometry.hitTest(const Offset(10, 100)), BlockHitRegion.outside);
      expect(geometry.hitTest(const Offset(190, 20)), BlockHitRegion.outside);
    });

    test('expands socket hit regions without changing visual bounds', () {
      expect(
        geometry.expandSocketHitRect(const Rect.fromLTWH(10, 10, 20, 12)),
        const Rect.fromLTWH(6, 6, 28, 20),
      );
    });

    test('does not expose a cavity region for a simple statement block', () {
      const simple = BlockLayoutGeometry(size: Size(120, 48));
      expect(simple.cavityRect, Rect.zero);
      expect(simple.hitTest(const Offset(20, 20)), BlockHitRegion.header);
    });

    test('clamps cavity geometry for undersized blocks', () {
      const tiny = BlockLayoutGeometry(size: Size(12, 20), hasCavity: true);
      expect(tiny.cavityRect.width, 0);
      expect(tiny.cavityRect.height, 0);
      expect(tiny.hitTest(const Offset(4, 4)), BlockHitRegion.header);
    });

    test('uses the painted outline to reject transparent cut-outs', () {
      const size = Size(120, 60);
      final painter = BlockPainter('reporter', 0xFF000000, false);
      final path = painter.pathFor(size);
      final hitGeometry = BlockLayoutGeometry(size: size);

      expect(painter.containsPoint(const Offset(60, 30), size), isTrue);
      expect(
        hitGeometry.hitTest(const Offset(1, 1), outline: path),
        BlockHitRegion.outside,
      );
      expect(
        hitGeometry.hitTest(const Offset(60, 30), outline: path),
        BlockHitRegion.header,
      );
    });
  });
}
