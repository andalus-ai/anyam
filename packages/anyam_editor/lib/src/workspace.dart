import 'dart:convert';
import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:anyam_core/anyam_core.dart';
import 'package:anyam_lessons/anyam_lessons.dart';

final workspace = ChangeNotifierProvider<Workspace>(
    (_) => throw UnimplementedError('Override with a Workspace'));

const stackType = '_stack'; // a loose stack on the canvas

class Workspace extends ChangeNotifier implements Turtle {
  Workspace(this.registry);
  final BlockRegistry registry;
  List<Block> blocks = [];
  final lines = <(Offset, Offset)>[];
  Offset pos = Offset.zero;
  double heading = 0;
  String? active, error;
  String language = 'Python';
  bool running = false, _stop = false;
  var _id = 0, revision = 0;
  final _undo = <List<Block>>[], _redo = <List<Block>>[];
  String? _lastEdit;

  Block create(String type) {
    final def = registry[type];
    return Block('b${_id++}', type, {...def.defaults},
        {for (final s in def.slots) s: <Block>[]});
  }

  bool contains(Block b, String id) =>
      b.id == id ||
      b.inputs.values.any((c) => contains(c, id)) ||
      b.slots.values.any((l) => l.any((c) => contains(c, id)));

  List<Block> _map(List<Block> list, Block? Function(Block) f) => [
        for (final b in list)
          if (f(b) case final n?)
            n.copyWith(slots: {
              for (final e in n.slots.entries) e.key: _map(e.value, f)
            }, inputs: {
              for (final e in n.inputs.entries)
                if (_map([e.value], f) case [final c]) e.key: c
            })
      ];

  void _commit(List<Block> next, {String? edit}) {
    if (edit == null || edit != _lastEdit) _undo.add(blocks);
    _lastEdit = edit;
    _redo.clear();
    blocks = [
      ...next.where((b) => b.at == null),
      ...next.where((b) =>
          b.at != null &&
          !(b.type == stackType && b.slots['body']!.isEmpty))
    ];
    notifyListeners();
  }

  void _travel(List<List<Block>> from, List<List<Block>> to) {
    if (from.isEmpty) return;
    to.add(blocks);
    blocks = from.removeLast();
    _lastEdit = null;
    revision++;
    notifyListeners();
  }

  void undo() => _travel(_undo, _redo);
  void redo() => _travel(_redo, _undo);

  void remove(String id) =>
      _commit(_map(blocks, (b) => b.id == id ? null : b));

  /// Insert or move [block]. A null [parent] means the top level.
  void drop(Block block,
      {String? parent, String slot = 'body', required int index}) {
    if (!isStatement(block)) return;
    final moving = block.type == stackType ? block.slots['body']! : [block];
    if (parent != null && contains(block, parent)) return;
    List<Block> place(List<Block> list) {
      final old = list.indexWhere((b) => b.id == block.id);
      final out = _map(list, (b) => b.id == block.id ? null : b);
      final at = old >= 0 && old < index ? index - 1 : index;
      return out
        ..insertAll(
            min(at, out.length), [for (final m in moving) m.place(null)]);
    }

    List<Block> walk(List<Block> list) => [
          for (final b in list)
            if (b.id != block.id)
              b.copyWith(slots: {
                for (final e in b.slots.entries)
                  e.key: b.id == parent && e.key == slot
                      ? place(e.value)
                      : walk(e.value)
              })
        ];
    _commit(parent == null ? place(blocks) : walk(blocks));
  }

  /// Put a value block into an input of [parent].
  void plug(Block block, String parent, String key) {
    if (contains(block, parent)) return;
    final rest = _map(blocks, (b) => b.id == block.id ? null : b);
    _commit(_map(
        rest,
        (b) => b.id == parent
            ? b.copyWith(inputs: {...b.inputs, key: block.place(null)})
            : b));
  }

  bool isStatement(Block b) =>
      b.type == stackType || registry[b.type].kind == 'statement';

  /// Leave a block loose on the canvas. Loose stacks do not run.
  void float(Block block, double x, double y) {
    final loose = block.type != stackType && isStatement(block)
        ? Block('b${_id++}', stackType, const {}, {
            'body': [block.place(null)]
          })
        : block;
    _commit([
      ..._map(blocks, (b) => b.id == block.id ? null : b),
      loose.place((x, y)),
    ]);
  }

  Challenge? challenge;
  bool solved = false;
  void choose(Challenge? next) {
    challenge = next;
    solved = false;
    notifyListeners();
  }

  (double, double)? _point(dynamic at) => at == null
      ? null
      : ((at[0] as num).toDouble(), (at[1] as num).toDouble());

  void edit(String id, String key, String value) => _commit(
      _map(
          blocks,
          (b) => b.id == id
              ? b.copyWith(values: {...b.values, key: value})
              : b),
      edit: '$id.$key');

  String encode() => jsonEncode(
      {'version': 1, 'blocks': [for (final b in blocks) b.toJson()]});

  Block _decode(dynamic j) {
    if (j['type'] == stackType) {
      return Block('b${_id++}', stackType, const {}, {
        'body': [for (final c in j['slots']['body'] as List) _decode(c)]
      }).place(_point(j['at']));
    }
    final b = create(j['type'] as String);
    return b.copyWith(values: {
      ...b.values,
      ...Map<String, String>.from(j['values'] as Map)
    }, inputs: {
      for (final e in (j['inputs'] as Map? ?? {}).entries)
        e.key as String: _decode(e.value)
    }, slots: {
      for (final s in b.slots.keys)
        s: [for (final c in j['slots'][s] as List) _decode(c)]
    }).place(_point(j['at']));
  }

  void open(String raw) {
    try {
      _commit([for (final j in jsonDecode(raw)['blocks'] as List) _decode(j)]);
      error = null;
      revision++;
    } catch (_) {
      error = 'The saved project could not be opened.';
    }
    notifyListeners();
  }

  Future<void> save() async =>
      (await SharedPreferences.getInstance()).setString('anyam', encode());

  Future<void> load() async {
    final raw = (await SharedPreferences.getInstance()).getString('anyam');
    if (raw != null) open(raw);
  }

  void show(String l) {
    language = l;
    notifyListeners();
  }

  @override
  void move(num d) {
    final a = heading * pi / 180;
    final next = pos + Offset(cos(a), sin(a)) * d.toDouble();
    if (state['pen'] != false) lines.add((pos, next));
    pos = next;
  }

  final said = <String>[];
  @override
  final state = <String, Object>{};
  @override
  void say(String text) => said.add(text);

  @override
  void turn(num d) => heading += d;

  void stop() => _stop = true;

  Future<void> run() async {
    error = null;
    lines.clear();
    said.clear();
    state.clear();
    solved = false;
    pos = Offset.zero;
    heading = 0;
    _stop = false;
    try {
      final program = registry.compile(blocks);
      running = true;
      final done = await Interpreter(this, (id) async {
        active = id;
        notifyListeners();
        await Future.delayed(const Duration(milliseconds: 120));
        return !_stop;
      }, registry.ops).run(program.body);
      final drawn = [
        for (final (a, b) in lines) ((a.dx, a.dy), (b.dx, b.dy))
      ];
      solved = done && (challenge?.matches(drawn) ?? false);
    } on CompileError catch (e) {
      error = e.message;
    }
    running = false;
    active = null;
    notifyListeners();
  }
}

