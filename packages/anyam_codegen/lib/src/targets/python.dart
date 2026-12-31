import '../target.dart';

const pythonTarget = Target(
  {
    'move': 'turtle.forward({{n}})',
    'turn': 'turtle.right({{n}})',
    'set': 'v_{{name}} = {{n}}',
    'add': 'v_{{name}} += {{n}}',
    'repeat': 'for i{{d}} in range(int({{n}})):\n{{body}}',
    'if': 'if {{c}}:\n{{body}}',
    'else': 'else:\n{{body}}',
    'event':
        'def on_{{name}}(x, y):\n{{body}}\n\nturtle.onscreenclick(on_{{name}})',
    'decl': 'v_{{name}} = 0',
    'program': 'import turtle\n\n{{decls}}\n{{body}}\nturtle.done()\n',
  },
  '    ',
  emptyBody: 'pass',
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
