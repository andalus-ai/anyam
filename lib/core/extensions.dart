import 'ir.dart';
import 'language.dart';

/// Implement this to add blocks without touching the editor.
abstract interface class AnyamExtension {
  void register(BlockRegistry r);
}

class CoreBlocks implements AnyamExtension {
  @override
  void register(BlockRegistry r) {
    const blue = 0xFF2F5D8C, red = 0xFF9C3D54, green = 0xFF3F7A5A;
    r
      ..register(BlockDef('move', 'Move {steps} steps', 'stack', blue,
          {'steps': '100'}, (b, s) => Move(b.id, s.input(b, 'steps'))))
      ..register(BlockDef('turn', 'Turn right {degrees} degrees', 'stack', blue,
          {'degrees': '90'},
          (b, s) => Turn(b.id, s.input(b, 'degrees'))))
      ..register(BlockDef(
          'repeat',
          'Repeat {count} times',
          'cavity',
          red,
          {'count': '4'},
          (b, s) => Repeat(
              b.id, s.input(b, 'count'), s.lower(b.slots['body']!)),
          slots: ['body']))
      ..register(BlockDef(
          'if',
          'If {condition}',
          'cavity',
          red,
          {'condition': ''},
          (b, s) => If(b.id, s.condition(b, 'condition'),
              s.lower(b.slots['body']!), s.lower(b.slots['else']!)),
          slots: ['body', 'else']))
      ..register(BlockDef(
          'compare',
          '{left} {op} {right}',
          'boolean',
          0xFFB7791F,
          {'left': '1', 'op': '<', 'right': '2'},
          (b, s) => Compare(
              s.input(b, 'left'),
              b.values['op'] == '=' ? '==' : b.values['op']!,
              s.input(b, 'right')),
          options: {'op': ['<', '>', '=']}))
      ..register(BlockDef(
          'math',
          '{left} {op} {right}',
          'reporter',
          green,
          {'left': '1', 'op': '+', 'right': '2'},
          (b, s) => Binary(
              s.input(b, 'left'), b.values['op']!, s.input(b, 'right')),
          options: {'op': ['+', '-', '*']}))
      ..register(BlockDef('set', 'Set {name} to {value}', 'stack', green,
          {'name': 'size', 'value': '20'}, (b, s) {
        final value = s.input(b, 'value');
        final name = s.name(b.values['name']!);
        s.variables.add(name);
        return Assign(b.id, name, value, add: false);
      }))
      ..register(BlockDef('change', 'Change {name} by {value}', 'stack', green,
          {'name': 'size', 'value': '10'}, (b, s) {
        final target = s.input(b, 'name');
        if (target is! VarRef) throw CompileError('Change needs a variable.');
        return Assign(b.id, target.name, s.input(b, 'value'), add: true);
      }));
  }
}

/// Example extension: a new block built from existing IR nodes.
class ShapeBlocks implements AnyamExtension {
  @override
  void register(BlockRegistry r) => r.register(BlockDef(
      'square',
      'Draw square of {size}',
      'stack',
      0xFF7A4E9C,
      {'size': '80'},
      (b, s) => Repeat(b.id, NumLit(4), [
            Move(b.id, s.input(b, 'size')),
            Turn(b.id, NumLit(90)),
          ])));
}

BlockRegistry buildRegistry(
    [List<AnyamExtension>? extensions]) {
  final r = BlockRegistry();
  for (final e in extensions ?? [CoreBlocks(), ShapeBlocks()]) {
    e.register(r);
  }
  return r;
}
