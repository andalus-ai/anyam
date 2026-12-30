import 'package:anyam_lessons/anyam_lessons.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final square = challenges.firstWhere((c) => c.id == 'square');

  test('ids are unique and every challenge has three hints', () {
    expect({for (final c in challenges) c.id}, hasLength(challenges.length));
    for (final c in challenges) {
      expect(challengeHints[c.id], hasLength(3), reason: c.id);
    }
  });

  test('direction and split sides do not matter', () {
    final drawn = <Segment>[
      for (final (a, b) in square.lines.reversed) ...[
        (b, ((a.$1 + b.$1) / 2, (a.$2 + b.$2) / 2)),
        (((a.$1 + b.$1) / 2, (a.$2 + b.$2) / 2), a),
      ]
    ];
    expect(square.matches(drawn), isTrue);
  });

  test('a missing side or a gap does not count', () {
    expect(square.matches(square.lines.sublist(1)), isFalse);
    expect(
        square.matches([
          ((0, 0), (40, 0)),
          ((60, 0), (100, 0)),
          ...square.lines.sublist(1),
        ]),
        isFalse);
  });
}
