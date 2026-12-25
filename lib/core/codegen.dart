import 'dart:convert';
import 'package:mustache_template/mustache_template.dart';
import 'ir.dart';

class Target {
  const Target(this.templates, this.indent);
  final Map<String, String> templates;
  final String indent;
}

const targets = <String, Target>{
  'Python': Target({
    'move': 'turtle.forward({{n}})',
    'turn': 'turtle.right({{n}})',
    'set': 'v_{{name}} = {{n}}',
    'add': 'v_{{name}} += {{n}}',
    'repeat': 'for i{{d}} in range(int({{n}})):\n{{body}}',
    'if': 'if {{c}}:\n{{body}}',
    'else': 'else:\n{{body}}',
    'decl': 'v_{{name}} = 0',
    'program': 'import turtle\n\n{{decls}}\n{{body}}\nturtle.done()\n',
  }, '    '),
  'JavaScript': Target({
    'move': 'turtle.move({{n}});',
    'turn': 'turtle.turn({{n}});',
    'set': 'v_{{name}} = {{n}};',
    'add': 'v_{{name}} += {{n}};',
    'repeat':
        'for (let i{{d}} = 0; i{{d}} < Math.trunc({{n}}); i{{d}}++) {\n{{body}}\n}',
    'if': 'if ({{c}}) {\n{{body}}\n}',
    'else': 'else {\n{{body}}\n}',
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
  }, '  '),
  'Dart': Target({
    'move': 'turtle.move({{n}});',
    'turn': 'turtle.turn({{n}});',
    'set': 'v_{{name}} = {{n}};',
    'add': 'v_{{name}} += {{n}};',
    'repeat':
        'for (var i{{d}} = 0; i{{d}} < ({{n}}).toInt(); i{{d}}++) {\n{{body}}\n}',
    'if': 'if ({{c}}) {\n{{body}}\n}',
    'else': 'else {\n{{body}}\n}',
    'decl': '  num v_{{name}} = 0;',
    'program': r'''
import 'dart:math';

class Turtle {
  double x = 0, y = 0, heading = 0;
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
  }, '  '),
};

String generate(Program program, String language) {
  if (language == 'IR') {
    return const JsonEncoder.withIndent('  ').convert(program.toJson());
  }
  final target = targets[language]!;
  final vars = <String>{};
  String fill(String key, Map<String, Object> data) =>
      Template(target.templates[key]!, htmlEscapeValues: false)
          .renderString(data);
  String indent(String code) =>
      code.split('\n').map((l) => '${target.indent}$l').join('\n');
  String value(Expr e) => switch (e) {
        NumLit(:final value) => '$value',
        VarRef(:final name) => 'v_$name',
        Binary(:final left, :final op, :final right) =>
          '(${value(left)} $op ${value(right)})',
      };

  String block(List<Stmt> body, int depth) => body.map((s) {
        switch (s) {
          case Move():
            return fill('move', {'n': value(s.steps)});
          case Turn():
            return fill('turn', {'n': value(s.degrees)});
          case Assign():
            vars.add(s.name);
            return fill(s.add ? 'add' : 'set',
                {'name': s.name, 'n': value(s.value)});
          case If():
            String branch(List<Stmt> list) {
              var code = block(list, depth + 1);
              if (code.isEmpty && language == 'Python') code = 'pass';
              return indent(code);
            }
            final c = s.condition;
            var out = fill('if', {
              'c': '${value(c.left)} ${c.op} ${value(c.right)}',
              'body': branch(s.then)
            });
            if (s.orElse.isNotEmpty) {
              out += '\n${fill('else', {'body': branch(s.orElse)})}';
            }
            return out;
          case Repeat():
            var inner = block(s.body, depth + 1);
            if (inner.isEmpty && language == 'Python') inner = 'pass';
            return fill('repeat',
                {'d': depth, 'n': value(s.count), 'body': indent(inner)});
        }
      }).join('\n');

  var body = block(program.body, 0);
  if (language == 'Dart') body = indent(body);
  final decls = vars.map((v) => fill('decl', {'name': v})).join('\n');
  return fill('program', {'decls': decls, 'body': body});
}
