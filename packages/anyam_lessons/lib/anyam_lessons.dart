typedef Point = (double, double);
typedef Segment = (Point, Point);

/// A drawing to reproduce. Solved when the same lines are on the stage.
class Challenge {
  const Challenge(this.title, this.hint, this.lines, {String? id}) : _id = id;
  final String? _id;

  /// Stored in saved progress, so keep it stable when renaming a title.
  String get id => _id ?? title;
  final String title, hint;
  final List<Segment> lines;

  bool matches(List<Segment> drawn) {
    final a = _keys(drawn), b = _keys(lines);
    return a.length == b.length && a.containsAll(b);
  }

  static Set<String> _keys(List<Segment> list) => {
        for (final (p, q) in list)
          (['${p.$1.round()},${p.$2.round()}', '${q.$1.round()},${q.$2.round()}']
                ..sort())
              .join(' ')
      };
}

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
];
