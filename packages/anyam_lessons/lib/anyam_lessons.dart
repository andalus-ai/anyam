import 'dart:math';

typedef Point = (double, double);
typedef Segment = (Point, Point);

/// A drawing to reproduce. Solved when the same lines are on the stage.
class Challenge {
  const Challenge(
    this.title,
    this.hint,
    this.lines, {
    String? id,
    this.level = Level.easy,
  }) : _id = id;
  final Level level;
  final String? _id;

  /// Stored in saved progress, so keep it stable when renaming a title.
  String get id => _id ?? title;
  final String title, hint;
  final List<Segment> lines;

  bool matches(List<Segment> drawn) {
    final a = _keys(drawn), b = _keys(lines);
    return a.length == b.length && a.containsAll(b);
  }

  /// Compares what is visible: touching or overlapping pieces of one straight
  /// line are merged, so a side drawn in two moves still counts.
  static Set<String> _keys(List<Segment> list) {
    final lines = <String, List<(double, double)>>{};
    for (final (p, q) in list) {
      var dx = q.$1 - p.$1, dy = q.$2 - p.$2;
      final length = sqrt(dx * dx + dy * dy);
      if (length < 0.5) continue;
      dx /= length;
      dy /= length;
      if (dx < -1e-6 || (dx.abs() <= 1e-6 && dy < 0)) {
        dx = -dx;
        dy = -dy;
      }
      final key =
          '${(dx * 100).round()},${(dy * 100).round()},'
          '${(p.$1 * dy - p.$2 * dx).round()}';
      final a = p.$1 * dx + p.$2 * dy, b = q.$1 * dx + q.$2 * dy;
      lines.putIfAbsent(key, () => []).add((min(a, b), max(a, b)));
    }
    final keys = <String>{};
    for (final MapEntry(:key, value: spans) in lines.entries) {
      spans.sort((x, y) => x.$1.compareTo(y.$1));
      var (start, end) = spans.first;
      for (final (from, to) in spans.skip(1)) {
        if (from > end + 1) {
          keys.add('$key:${start.round()},${end.round()}');
          start = from;
          end = to;
        } else {
          end = max(end, to);
        }
      }
      keys.add('$key:${start.round()},${end.round()}');
    }
    return keys;
  }
}

enum Level { easy, medium, hard }

const challenges = [
  Challenge('Square', 'Repeat 4 times: move 100, turn 90.', [
    ((0, 0), (100, 0)),
    ((100, 0), (100, 100)),
    ((100, 100), (0, 100)),
    ((0, 100), (0, 0)),
  ], id: 'square'),
  Challenge('Triangle', 'Three sides of 120. How far should you turn?', [
    ((0, 0), (120, 0)),
    ((120, 0), (60, 103.92)),
    ((60, 103.92), (0, 0)),
  ], id: 'triangle'),
  Challenge('Two dashes', 'Lift the pen to leave a gap of 40.', [
    ((0, 0), (40, 0)),
    ((80, 0), (120, 0)),
  ], id: 'two-dashes'),
  Challenge(
    'Rectangle',
    'Two long sides of 120, two short sides of 60.',
    [
      ((0, 0), (120, 0)),
      ((120, 0), (120, 60)),
      ((120, 60), (0, 60)),
      ((0, 60), (0, 0)),
    ],
    id: 'rectangle',
    level: Level.medium,
  ),
  Challenge(
    'Hexagon',
    'Six sides of 60. All the turns add up to 360.',
    [
      ((0, 0), (60, 0)),
      ((60, 0), (90, 51.96)),
      ((90, 51.96), (60, 103.92)),
      ((60, 103.92), (0, 103.92)),
      ((0, 103.92), (-30, 51.96)),
      ((-30, 51.96), (0, 0)),
    ],
    id: 'hexagon',
    level: Level.medium,
  ),
  Challenge(
    'Dashed line',
    'Repeat: draw 20, lift the pen, skip 20.',
    [
      ((0, 0), (20, 0)),
      ((40, 0), (60, 0)),
      ((80, 0), (100, 0)),
      ((120, 0), (140, 0)),
    ],
    id: 'dashed-line',
    level: Level.medium,
  ),
  Challenge(
    'Stairs',
    'Four steps of 30. Turning -90 goes left.',
    [
      ((0, 0), (30, 0)),
      ((30, 0), (30, 30)),
      ((30, 30), (60, 30)),
      ((60, 30), (60, 60)),
      ((60, 60), (90, 60)),
      ((90, 60), (90, 90)),
      ((90, 90), (120, 90)),
      ((120, 90), (120, 120)),
    ],
    id: 'stairs',
    level: Level.hard,
  ),
  Challenge(
    'Spiral',
    'Start with size 20 and grow it by 10, eight times.',
    [
      ((0, 0), (20, 0)),
      ((20, 0), (20, 30)),
      ((20, 30), (-20, 30)),
      ((-20, 30), (-20, -20)),
      ((-20, -20), (40, -20)),
      ((40, -20), (40, 50)),
      ((40, 50), (-40, 50)),
      ((-40, 50), (-40, -40)),
    ],
    id: 'spiral',
    level: Level.hard,
  ),
];

/// Steps revealed one at a time, keyed by challenge id.
const challengeHints = <String, List<String>>{
  'square': [
    'Add a repeat block and set it to 4.',
    'Put move 100 inside it.',
    'Below move, add turn 90.',
  ],
  'triangle': [
    'Repeat 3 times.',
    'Move 120 inside the repeat.',
    'Turn 120 after each move.',
  ],
  'two-dashes': [
    'Move 40.',
    'Pen up, then move 40.',
    'Pen down, then move 40 again.',
  ],
  'rectangle': [
    'Repeat 2 times.',
    'Move 120 and turn 90.',
    'Then move 60 and turn 90.',
  ],
  'hexagon': [
    'Repeat 6 times.',
    'Move 60 inside the repeat.',
    'Six turns make 360, so turn 60.',
  ],
  'dashed-line': [
    'Repeat 4 times.',
    'Move 20 with the pen down.',
    'Pen up, move 20, pen down.',
  ],
  'stairs': [
    'Repeat 4 times.',
    'Move 30, turn 90, move 30.',
    'Finish each step with turn -90.',
  ],
  'spiral': [
    'Set size to 20, then repeat 8 times.',
    'Move size and turn 90.',
    'Change size by 10 inside the repeat.',
  ],
};
