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

/// Registry shared with the legacy mutable [targets] map.
final targetRegistry = TargetRegistry(targets);

String generate(Program program, String language,
        [Map<String, Op> ops = const {}]) =>
    generateMapped(program, language, ops).code;

/// Generated source plus, per block id, the line numbers (from 0) it starts.
typedef MappedCode = ({String code, Map<String, Set<int>> lines});

MappedCode generateMapped(Program program, String language,
    [Map<String, Op> ops = const {}]) {
  if (language == 'IR') {
    return (
      code: const JsonEncoder.withIndent('  ').convert(program.toJson()),
      lines: const {}
    );
  }
  final target = targetRegistry.resolve(language);
  final diagnostics = validateTargetFeatures(program, target, language, ops);
  if (diagnostics.isNotEmpty) throw CodegenException.multiple(diagnostics);
  final vars = <String>{};
  String fill(String key, Map<String, Object> data) {
    final template = target.templates[key];
    if (template == null) {
      throw CodegenException(
        CodegenDiagnostic(
          code: 'unsupported_template',
          message: 'Target "$language" does not provide the "$key" template.',
          blockId: data['blockId'] as String?,
        ),
      );
    }
    return Template(template, htmlEscapeValues: false).renderString(data);
  }
  String indent(String code) =>
      code.split('\n').map((l) => '${target.indent}$l').join('\n');
  String value(Expr e) => switch (e) {
        NumLit(:final value) => '$value',
        VarRef(:final name) => 'v_$name',
        Binary(:final left, :final op, :final right) =>
          '(${value(left)} $op ${value(right)})',
      };

  late final String Function(List<Stmt>, int) block;
  String statement(Stmt s, int depth) {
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
                (throw CodegenException(
                  CodegenDiagnostic(
                    code: 'unsupported_operation',
                    message: '"${s.op}" cannot export to $language.',
                    blockId: s.blockId,
                  ),
                ));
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
      }
  block = (body, depth) => body
      .map((s) => '\u0001${s.blockId}\u0002${statement(s, depth)}')
      .join('\n');

  var body = block(program.body, 0);
  final events = <String, List<Stmt>>{};
  for (final h in program.handlers) {
    events.putIfAbsent(h.event, () => []).addAll(h.body);
  }
  final bodies = {
    for (final e in events.entries) e.key: block(e.value, 0)
  };
  for (final e in bodies.entries) {
    var code = e.value.isEmpty ? target.emptyBody : e.value;
    if (language == 'Python' && vars.isNotEmpty) {
      code = 'global ${vars.map((v) => 'v_$v').join(', ')}\n$code';
    }
    body += '\n${fill('event', {'name': e.key, 'body': indent(code)})}';
  }
  if (target.indentBody) body = indent(body);
  final decls = vars.map((v) => fill('decl', {'name': v})).join('\n');
  final marked = fill('program', {'decls': decls, 'body': body}).split('\n');
  final mark = RegExp('\u0001(.*?)\u0002');
  final lines = <String, Set<int>>{};
  for (var i = 0; i < marked.length; i++) {
    for (final m in mark.allMatches(marked[i])) {
      lines.putIfAbsent(m[1]!, () => {}).add(i);
    }
  }
  return (code: marked.join('\n').replaceAll(mark, ''), lines: lines);
}


/// Checks the complete program before rendering so unsupported constructs are
/// reported together rather than failing at the first missing template.
List<CodegenDiagnostic> validateTargetFeatures(
  Program program,
  Target target,
  String language, [
  Map<String, Op> ops = const {},
]) {
  final supported = target.supportedFeatures;
  if (supported == null) return const [];
  final diagnostics = <CodegenDiagnostic>[];

  void requireFeature(CodegenFeature feature, String blockId) {
    if (!supported.contains(feature)) {
      diagnostics.add(CodegenDiagnostic(
        code: 'unsupported_feature',
        message: 'Target "$language" does not support the "${feature.name}" feature.',
        blockId: blockId,
      ));
    }
  }

  void checkExpr(Expr expr, String blockId) {
    switch (expr) {
      case NumLit():
        return;
      case VarRef():
        requireFeature(CodegenFeature.variables, blockId);
        return;
      case Binary(:final left, :final right):
        requireFeature(CodegenFeature.binaryExpressions, blockId);
        checkExpr(left, blockId);
        checkExpr(right, blockId);
    }
  }

  void checkStatements(List<Stmt> statements) {
    for (final statement in statements) {
      switch (statement) {
        case Move(:final blockId, :final steps):
          requireFeature(CodegenFeature.movement, blockId);
          checkExpr(steps, blockId);
        case Turn(:final blockId, :final degrees):
          requireFeature(CodegenFeature.movement, blockId);
          checkExpr(degrees, blockId);
        case Assign(:final blockId, :final value):
          requireFeature(CodegenFeature.variables, blockId);
          checkExpr(value, blockId);
        case If(:final blockId, :final condition, :final then, :final orElse):
          requireFeature(CodegenFeature.conditionals, blockId);
          checkExpr(condition.left, blockId);
          checkExpr(condition.right, blockId);
          checkStatements(then);
          checkStatements(orElse);
        case Repeat(:final blockId, :final count, :final body):
          requireFeature(CodegenFeature.repeat, blockId);
          checkExpr(count, blockId);
          checkStatements(body);
        case Custom(:final blockId, :final op, :final args):
          requireFeature(CodegenFeature.customOperations, blockId);
          for (final expr in args.values) {
            checkExpr(expr, blockId);
          }
          if (ops[op]?.templates[language] == null) {
            diagnostics.add(CodegenDiagnostic(
              code: 'unsupported_operation',
              message: '"$op" cannot export to $language.',
              blockId: blockId,
            ));
          }
      }
    }
  }

  checkStatements(program.body);
  for (final handler in program.handlers) {
    requireFeature(CodegenFeature.eventHandlers, handler.blockId);
    checkStatements(handler.body);
  }
  return List.unmodifiable(diagnostics);
}
