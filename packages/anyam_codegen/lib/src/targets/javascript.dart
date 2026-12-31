import '../target.dart';

const javascriptTarget = Target(
  {
    'move': 'turtle.move({{n}});',
    'turn': 'turtle.turn({{n}});',
    'set': 'v_{{name}} = {{n}};',
    'add': 'v_{{name}} += {{n}};',
    'repeat':
        'for (let i{{d}} = 0; i{{d}} < Math.trunc({{n}}); i{{d}}++) {\n{{body}}\n}',
    'if': 'if ({{c}}) {\n{{body}}\n}',
    'else': 'else {\n{{body}}\n}',
    'event': 'function on_{{name}}() {\n{{body}}\n}',
    'decl': 'let v_{{name}} = 0;',
    'program': r'''
const turtle = {
  x: 0, y: 0, heading: 0,
  move(d) {
    this.x += Math.cos(this.heading * Math.PI / 180) * d;
    this.y += Math.sin(this.heading * Math.PI / 180) * d;
    console.log(Math.round(this.x), Math.round(this.y));
  },
  turn(d) { this.heading += d; },
};
{{decls}}
{{body}}
''',
  },
  '  ',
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
