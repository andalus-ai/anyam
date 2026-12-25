import 'dart:convert';
import 'package:mustache_template/mustache_template.dart';
import 'package:anyam_core/anyam_core.dart';
import 'target.dart';
import 'targets/python.dart';
import 'targets/javascript.dart';
import 'targets/dart.dart';
import 'targets/flutter.dart';

/// Add a language with targets['Lua'] = Target(...).
final targets = <String, Target>{
  'Python': pythonTarget,
  'JavaScript': javascriptTarget,
  'Dart': dartTarget,
  'Flutter': flutterTarget,
};

String generate(Program program, String language,
    [Map<String, Op> ops = const {}]) {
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
            return fill('move', {'n': value(s.steps), 'blockId': s.blockId});
          case Turn():
            return fill('turn', {'n': value(s.degrees), 'blockId': s.blockId});
          case Assign():
            vars.add(s.name);
            return fill(s.add ? 'add' : 'set',
                {'name': s.name, 'n': value(s.value), 'blockId': s.blockId});
          case If():
            String branch(List<Stmt> list) {
              var code = block(list, depth + 1);
              if (code.isEmpty) code = target.emptyBody;
              return indent(code);
            }
            final c = s.condition;
            var out = fill('if', {
              'c': '${value(c.left)} ${c.op} ${value(c.right)}',
              'body': branch(s.then),
              'blockId': s.blockId
            });
            if (s.orElse.isNotEmpty) {
              out += '\n${fill('else', {'body': branch(s.orElse)})}';
            }
            return out;
          case Custom():
            final template = ops[s.op]?.templates[language] ??
                (throw CompileError('"${s.op}" cannot export to $language.'));
            final code = Template(template, htmlEscapeValues: false).renderString(
                {for (final e in s.args.entries) e.key: value(e.value)});
            return target.templates.containsKey('visit')
                ? '${fill('visit', {'blockId': s.blockId})}\n$code'
                : code;
          case Repeat():
            var inner = block(s.body, depth + 1);
            if (inner.isEmpty) inner = target.emptyBody;
            return fill('repeat',
                {'d': depth, 'n': value(s.count), 'body': indent(inner), 'blockId': s.blockId});
        }
      }).join('\n');

  var body = block(program.body, 0);
  if (target.indentBody) body = indent(body);
  final decls = vars.map((v) => fill('decl', {'name': v})).join('\n');
  return fill('program', {'decls': decls, 'body': body});
}
