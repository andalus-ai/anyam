import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:anyam_design_system/anyam_design_system.dart';

void main() {
  testWidgets('routes pointer events only through the painted outline', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: BlockPathHitTest(
            shape: 'reporter',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => taps++,
              child: const SizedBox(width: 100, height: 40),
            ),
          ),
        ),
      ),
    );

    final box = tester.getRect(find.byType(BlockPathHitTest));
    await tester.tapAt(box.topLeft + const Offset(1, 1));
    await tester.pump();
    expect(taps, 0);

    await tester.tapAt(box.center);
    await tester.pump();
    expect(taps, 1);
  });
}
