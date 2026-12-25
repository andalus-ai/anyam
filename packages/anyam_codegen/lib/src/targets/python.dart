import '../target.dart';

const pythonTarget = Target({
    'move': 'turtle.forward({{n}})',
    'turn': 'turtle.right({{n}})',
    'set': 'v_{{name}} = {{n}}',
    'add': 'v_{{name}} += {{n}}',
    'repeat': 'for i{{d}} in range(int({{n}})):\n{{body}}',
    'if': 'if {{c}}:\n{{body}}',
    'else': 'else:\n{{body}}',
    'decl': 'v_{{name}} = 0',
    'program': 'import turtle\n\n{{decls}}\n{{body}}\nturtle.done()\n',
  }, '    ', emptyBody: 'pass');
