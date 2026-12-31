import '../target.dart';

const dartTarget = Target(
  {
    'move': 'turtle.move({{n}});',
    'turn': 'turtle.turn({{n}});',
    'set': 'v_{{name}} = {{n}};',
    'add': 'v_{{name}} += {{n}};',
    'repeat':
        'for (var i{{d}} = 0; i{{d}} < ({{n}}).toInt(); i{{d}}++) {\n{{body}}\n}',
    'if': 'if ({{c}}) {\n{{body}}\n}',
    'else': 'else {\n{{body}}\n}',
    'event': 'void on_{{name}}() {\n{{body}}\n}',
    'decl': '  num v_{{name}} = 0;',
    'program': r'''
import 'dart:math';


class Turtle {
  double x = 0, y = 0, heading = 0;
  bool penDown = true;
  void move(num d) {
    x += cos(heading * pi / 180) * d;
    y += sin(heading * pi / 180) * d;
    print('(${x.round()}, ${y.round()})');
  }
  void turn(num d) => heading += d;
}

void main() {
  final turtle = Turtle();
{{decls}}
{{body}}
}
''',
  },
  '  ',
  indentBody: true,
  supportedFeatures: {
    CodegenFeature.movement,
    CodegenFeature.variables,
    CodegenFeature.binaryExpressions,
    CodegenFeature.conditionals,
    CodegenFeature.repeat,
    CodegenFeature.eventHandlers,
    CodegenFeature.customOperations,
  },
);
