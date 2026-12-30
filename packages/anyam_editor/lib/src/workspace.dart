import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:anyam_core/anyam_core.dart';
import 'package:anyam_lessons/anyam_lessons.dart';

final workspace = ChangeNotifierProvider<Workspace>(
    (_) => throw UnimplementedError('Override with a Workspace'));

const stackType = '_stack';
const workspaceSchemaVersion = 2;

/// A numeric variable's transition across one VM instruction boundary.
class VariableChange {
  const VariableChange({
    required this.name,
    required this.previousValue,
    required this.value,
  });

  final String name;
  final num? previousValue;
  final num? value;
}

/// A safe, numeric condition that pauses execution when a variable changes
/// to a value satisfying the comparison. Expressions use: name <operator> number.
class VariableBreakpoint {
  const VariableBreakpoint({
    required this.expression,
    required this.name,
    required this.operator,
    required this.target,
  });

  final String expression;
  final String name;
  final String operator;
  final num target;

  bool matches(num value) => switch (operator) {
        '==' => value == target,
        '!=' => value != target,
        '<' => value < target,
        '<=' => value <= target,
        '>' => value > target,
        '>=' => value >= target,
        _ => false,
      };
}

class _WorkspaceCheckpoint {
  const _WorkspaceCheckpoint({
    required this.machine,
    required this.position,
    required this.heading,
    required this.lines,
    required this.said,
    required this.state,
  });

  final MachineSnapshot machine;
  final Offset position;
  final double heading;
  final List<(Offset, Offset)> lines;
  final List<String> said;
  final Map<String, Object> state;
}

class Workspace extends ChangeNotifier implements Turtle {
  Workspace(this.registry);
  final BlockRegistry registry;
  List<Block> _blocks = [];

  /// The editable program. The returned view cannot be mutated in place;
  /// callers must replace the program through the setter so execution history
  /// is invalidated whenever the source changes.
  List<Block> get blocks => List.unmodifiable(_blocks);
  set blocks(List<Block> value) {
    _blocks = List.of(value);
    _invalidateExecutionHistory();
  }

  void _invalidateExecutionHistory() {
    // If an edit arrives while the VM is yielding between instructions, stop
    // the old run and prevent it from repopulating the invalidated timeline.
    if (running) _stop = true;
    _machine = null;
    _program = null;
    _history.clear();
    _historyCursor = -1;
    runtimeTrace.clear();
    runtimeDiagnostic = null;
    active = null;
    lines.clear();
    said.clear();
    state.clear();
    pos = Offset.zero;
    heading = 0;
    solved = false;
  }
  final lines = <(Offset, Offset)>[];
  Offset pos = Offset.zero;
  double heading = 0;
  String? active, error;
  CompileDiagnostic? diagnostic;
  RuntimeDiagnostic? runtimeDiagnostic;
  final runtimeTrace = <RuntimeTraceEvent>[];
  String language = 'Python';
  bool running = false, _stop = false;
  bool _executionPaused = false;
  Completer<void>? _executionGate;
  int? _singleStepBudget;
  int? _stepOverEndExclusive;
  var _id = 0, revision = 0;
  final _undo = <List<Block>>[], _redo = <List<Block>>[];
  String? _lastEdit;

  String _newId() => 'b${_id++}';
  void _reserveId(String id) {
    if (id.startsWith('b')) {
      final value = int.tryParse(id.substring(1));
      if (value != null && value >= _id) _id = value + 1;
    }
  }
  Block create(String type) {
    final def = registry[type];
    return Block(_newId(), type, {...def.defaults},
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

  /// Remove several top-level or nested blocks in one undoable edit.
  void removeMany(Iterable<String> ids) {
    final selected = ids.toSet();
    if (selected.isEmpty) return;
    _commit(_map(blocks, (b) => selected.contains(b.id) ? null : b));
  }

  /// Whether a statement block can be inserted at this exact destination.
  /// This is shared by drag feedback and [drop] so invalid moves never appear
  /// as valid snap targets.
  bool canDrop(Block block, {String? parent, String slot = 'body'}) {
    if (!isStatement(block)) return false;
    if (parent == null) return true;
    if (contains(block, parent)) return false;
    final target = _find(blocks, parent);
    if (target == null) return false;
    // A loose stack is not a registered block; it only has a body.
    if (target.type == stackType) return slot == 'body';
    return registry[target.type].slots.contains(slot);
  }

  /// Insert or move [block]. A null [parent] means the top level.
  ///
  /// Invalid destinations and attempts to move a block into its own
  /// descendants are ignored. The insertion index is clamped after removing
  /// the source, so gap indices from the current list remain safe.
  void drop(Block block,
      {String? parent, String slot = 'body', required int index}) {
    if (!canDrop(block, parent: parent, slot: slot)) return;
    final moving = block.type == stackType ? block.slots['body']! : [block];
    if (parent != null) {
      final target = _find(blocks, parent);
      if (target == null ||
          !target.slots.containsKey(slot) ||
          contains(block, parent)) {
        return;
      }
    }
    List<Block> place(List<Block> list) {
      final old = list.indexWhere((b) => b.id == block.id);
      final out = _map(list, (b) => b.id == block.id ? null : b);
      final adjusted = old >= 0 && old < index ? index - 1 : index;
      final at = adjusted.clamp(0, out.length).toInt();
      out.insertAll(at, [for (final item in moving) item.place(null)]);
      return out;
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
  bool canPlug(Block block, String parent, String key) {
    if (block.type == stackType || contains(block, parent)) return false;
    final target = _find(blocks, parent);
    if (target == null) return false;
    final input = registry[target.type].inputConnector(key);
    if (input == null) return false;
    return ConnectorRules.canConnect(
        registry[block.type].outputConnector, input);
  }
  Block? _find(List<Block> source, String id) {
    for (final block in source) {
      if (block.id == id) return block;
      final nested = _find(block.inputs.values.toList(), id) ??
          _find(block.slots.values.expand((items) => items).toList(), id);
      if (nested != null) return nested;
    }
    return null;
  }
  void plug(Block block, String parent, String key) {
    if (!canPlug(block, parent, key)) return;
    final rest = _map(blocks, (b) => b.id == block.id ? null : b);
    _commit(_map(
        rest,
        (b) => b.id == parent
            ? b.copyWith(inputs: {...b.inputs, key: block.place(null)})
            : b));
  }
  bool isStatement(Block b) =>
      b.type == stackType || registry[b.type].kind == 'statement';
  /// Move the selected floating blocks with [block] in a single undoable edit.
  void floatSelected(
    Block block,
    double x,
    double y,
    Iterable<String> selectedIds,
  ) {
    final selected = selectedIds.toSet()..remove(block.id);
    final origin = block.at;
    final dx = origin == null ? 0.0 : x - origin.$1;
    final dy = origin == null ? 0.0 : y - origin.$2;
    final loose = block.type != stackType && isStatement(block)
        ? Block(_newId(), stackType, const {}, {
            'body': [block.place(null)]
          })
        : block;
    _commit([
      for (final current in blocks)
        if (current.id == block.id)
          ...[]
        else if (current.at case (final px, final py)
            when selected.contains(current.id))
          current.place((max(0, px + dx), max(0, py + dy)))
        else
          current,
      loose.place((x, y)),
    ]);
  }
  /// Nudge selected top-level floating blocks as one undoable edit.
  /// Positions are clamped to the non-negative canvas coordinate space.
  void moveFloatingBlocks(Iterable<String> ids, double dx, double dy) {
    final selected = ids.toSet();
    if (selected.isEmpty || (dx == 0 && dy == 0)) return;
    var changed = false;
    final next = [
      for (final block in blocks)
        if (block.at case (final x, final y) when selected.contains(block.id))
          block.place((max(0, x + dx), max(0, y + dy)))
        else
          block,
    ];
    for (var i = 0; i < blocks.length; i++) {
      if (next[i] != blocks[i]) changed = true;
    }
    if (changed) _commit(next);
  }

  void float(Block block, double x, double y) {
    final loose = block.type != stackType && isStatement(block)
        ? Block(_newId(), stackType, const {}, {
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
  static const _progressKey = 'anyam.completed';
  final completed = <String>{}; // challenge ids solved on this device

  Future<void> restoreProgress() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      completed.addAll(prefs.getStringList(_progressKey) ?? const []);
      notifyListeners();
    } catch (_) {
      // Progress is optional; the editor works without storage.
    }
  }

  Future<void> _saveProgress() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_progressKey, completed.toList()..sort());
    } catch (_) {
      error = 'Your progress could not be saved.';
      notifyListeners();
    }
  }
  int hintStep = 0;
  List<String> get hints => challengeHints[challenge?.id] ?? const [];
  String get hintText => hintStep == 0
      ? challenge?.hint ?? ''
      : 'Step $hintStep of ${hints.length}: ${hints[hintStep - 1]}';
  void nextHint() {
    if (hintStep >= hints.length) return;
    hintStep++;
    notifyListeners();
  }

  void choose(Challenge? next) {
    hintStep = 0;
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
  String encode() => jsonEncode({
        'format': 'anyam.workspace',
        'version': workspaceSchemaVersion,
        'blocks': [for (final b in blocks) b.toJson()]
      });
  Block _decode(dynamic json, Set<String> seenIds, {required bool requireIds}) {
    if (json is! Map) throw const FormatException('A block must be a JSON object.');
    final type = json['type'];
    if (type is! String) throw const FormatException('A block is missing its type.');
    final rawId = json['id'];
    if (requireIds && (rawId is! String || rawId.isEmpty)) {
      throw const FormatException('A version 2 block is missing its id.');
    }
    final id = rawId is String && rawId.isNotEmpty ? rawId : _newId();
    if (!seenIds.add(id)) throw FormatException('Duplicate block id "$id".');
    _reserveId(id);
    final rawValues = json['values'];
    if (rawValues != null && rawValues is! Map) {
      throw const FormatException('Block values must be an object.');
    }
    final values = <String, String>{
      if (rawValues is Map)
        for (final e in rawValues.entries)
          if (e.key is String && e.value is String)
            e.key as String: e.value as String
    };
    final rawInputs = json['inputs'];
    if (rawInputs != null && rawInputs is! Map) {
      throw const FormatException('Block inputs must be an object.');
    }
    final inputs = <String, Block>{
      if (rawInputs is Map)
        for (final e in rawInputs.entries)
          if (e.key is String)
            e.key as String: _decode(e.value, seenIds, requireIds: requireIds)
    };
    final rawSlots = json['slots'];
    if (rawSlots != null && rawSlots is! Map) {
      throw const FormatException('Block slots must be an object.');
    }
    final slots = <String, List<Block>>{};
    if (rawSlots is Map) {
      for (final e in rawSlots.entries) {
        if (e.key is! String || e.value is! List) {
          throw const FormatException('Each block slot must be a list.');
        }
        slots[e.key as String] = [
          for (final child in e.value as List)
            _decode(child, seenIds, requireIds: requireIds)
        ];
      }
    }
    if (type != stackType) {
      final def = registry[type];
      for (final slot in def.slots) {
        slots.putIfAbsent(slot, () => <Block>[]);
      }
      return Block(id, type, {...def.defaults, ...values}, slots, inputs,
          _point(json['at']));
    }
    return Block(id, stackType, values, slots, inputs, _point(json['at']));
  }
  List<Block> _readProject(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) throw const FormatException('Project data must be a JSON object.');
    final format = decoded['format'];
    if (format != null && format != 'anyam.workspace') {
      throw FormatException('Unsupported project format "$format".');
    }
    final version = decoded['version'];
    if (version is! int) throw const FormatException('Project is missing its schema version.');
    if (version < 1 || version > workspaceSchemaVersion) {
      throw FormatException('Unsupported workspace schema version $version.');
    }
    final rawBlocks = decoded['blocks'];
    if (rawBlocks is! List) throw const FormatException('Project blocks must be a list.');
    final ids = <String>{};
    return [
      for (final block in rawBlocks)
        _decode(block, ids, requireIds: version >= 2)
    ];
  }
  void open(String raw) {
    try {
      final decoded = _readProject(raw);
      _commit(decoded);
      error = null;
      revision++;
    } on FormatException catch (e) {
      error = e.message;
    } on CompileError catch (e) {
      error = e.message;
    } catch (_) {
      error = 'The saved project could not be opened.';
    }
    notifyListeners();
  }
  static const _projectsKey = 'anyam.projects';
  static const _oldKey = 'anyam'; // the earlier single save slot
  String? projectName;

  Map<String, String> _readAll(SharedPreferences prefs) {
    final old = prefs.getString(_oldKey), raw = prefs.getString(_projectsKey);
    return {
      if (old != null) 'My project': old,
      if (raw != null) ...Map<String, String>.from(jsonDecode(raw) as Map),
    };
  }

  /// Unreadable storage throws before any write, so nothing is overwritten.
  Future<void> _changeProjects(void Function(Map<String, String>) change) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final all = _readAll(prefs);
      change(all);
      if (!await prefs.setString(_projectsKey, jsonEncode(all))) {
        throw StateError('write failed');
      }
      await prefs.remove(_oldKey);
      error = null;
    } catch (_) {
      error = 'Saved projects could not be changed.';
    }
    notifyListeners();
  }

  Future<List<String>> projectNames() async {
    try {
      return _readAll(await SharedPreferences.getInstance()).keys.toList()
        ..sort();
    } catch (_) {
      error = 'Saved projects could not be read.';
      notifyListeners();
      return [];
    }
  }

  Future<void> saveAs(String name) async {
    await _changeProjects((all) => all[name] = encode());
    if (error == null) projectName = name;
  }

  Future<void> deleteProject(String name) async {
    await _changeProjects((all) => all.remove(name));
    if (error == null && projectName == name) projectName = null;
  }

  Future<void> openProject(String name) async {
    final raw = _readAll(await SharedPreferences.getInstance())[name];
    if (raw == null) return;
    stop();
    open(raw);
    if (error != null) return;
    projectName = name;
    _program = null; // a stage tap must not run the previous project
    _machine = null;
    lines.clear();
    notifyListeners();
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
  void stop() {
    _stop = true;
    _executionPaused = false;
    if (!(_executionGate?.isCompleted ?? true)) _executionGate!.complete();
  }

  bool get executionPaused => _executionPaused;
  bool get canControlExecution => running &&
      _machine != null &&
      _machine!.status != MachineStatus.completed &&
      _machine!.status != MachineStatus.failed;

  /// Pause after the current instruction has reached a checkpoint.
  void pauseExecution() {
    if (!canControlExecution || _executionPaused) return;
    _executionPaused = true;
    _singleStepBudget = null;
    _stepOverEndExclusive = null;
    notifyListeners();
  }

  /// Continue normal timed execution.
  void resumeExecution() {
    if (!canControlExecution || !_executionPaused) return;
    _executionPaused = false;
    _singleStepBudget = null;
    _stepOverEndExclusive = null;
    _releaseExecutionGate();
    notifyListeners();
  }

  /// Execute exactly one bytecode instruction, then pause again.
  void stepInto() {
    if (!canControlExecution || !_executionPaused) return;
    _singleStepBudget = 1;
    _stepOverEndExclusive = null;
    _executionPaused = false;
    _releaseExecutionGate();
    notifyListeners();
  }

  /// Execute the remaining adjacent bytecode instructions for the current
  /// source block, stopping before the next source block begins.
  ///
  /// This is instruction-stream stepping, not call-stack stepping: structured
  /// blocks that compile to jumps/loops may span multiple source block IDs.
  void stepOver() {
    final machine = _machine;
    if (!canControlExecution || !_executionPaused || machine == null) return;
    final pc = machine.programCounter;
    if (pc >= machine.program.instructions.length) {
      resumeExecution();
      return;
    }
    _singleStepBudget = null;
    final spans = machine.program.instructions[pc].sourceSpans;
    _stepOverEndExclusive = spans.isEmpty ? pc + 1 : spans.last.endExclusive;
    _executionPaused = false;
    _releaseExecutionGate();
    notifyListeners();
  }

  void _releaseExecutionGate() {
    final gate = _executionGate;
    if (gate != null && !gate.isCompleted) gate.complete();
  }
  AnyamMachine? _machine;
  Program? _program;

  /// Current VM variable store, exposed as an immutable view for inspectors.
  Map<String, num> get variables =>
      Map.unmodifiable(_machine?.variables ?? const <String, num>{});

  final _variableBreakpoints = <String, VariableBreakpoint>{};

  /// Conditional breakpoints keyed by their normalized comparison expression.
  List<VariableBreakpoint> get variableBreakpoints =>
      List.unmodifiable(_variableBreakpoints.values);

  /// Add a numeric condition such as count >= 10. No arbitrary code is evaluated.
  bool addVariableBreakpoint(String expression) {
    final normalized = expression.trim().replaceAll(RegExp(r'[ ]+'), ' ');
    final match = RegExp(
      r'^([A-Za-z_][A-Za-z0-9_]*)(==|!=|<=|>=|<|>)(-?([0-9]+([.][0-9]*)?|[.][0-9]+))$'
    ).firstMatch(normalized.replaceAll(' ', ''));
    if (match == null) return false;
    final target = num.tryParse(match.group(3)!);
    if (target == null || !target.isFinite) return false;
    final canonical = '${match.group(1)} ${match.group(2)} ${match.group(3)}';
    if (_variableBreakpoints.containsKey(canonical)) return false;
    _variableBreakpoints[canonical] = VariableBreakpoint(
      expression: canonical,
      name: match.group(1)!,
      operator: match.group(2)!,
      target: target,
    );
    notifyListeners();
    return true;
  }

  void removeVariableBreakpoint(String expression) {
    if (_variableBreakpoints.remove(expression) != null) notifyListeners();
  }

  bool _hasMatchingVariableBreakpoint(
      Map<String, num> previousValues, Map<String, num> currentValues) {
    for (final breakpoint in _variableBreakpoints.values) {
      final previous = previousValues[breakpoint.name];
      final current = currentValues[breakpoint.name];
      if (current != null && current != previous && breakpoint.matches(current)) {
        return true;
      }
    }
    return false;
  }
  /// Variable names selected for inspection, independent of timeline position.
  Set<String> get watchedVariables => Set.unmodifiable(_watchedVariables);

  /// Values are derived from the restored VM checkpoint, so Back/Forward and
  /// trace selection automatically update every watch without replaying code.
  Map<String, num?> get watchedValues => Map.unmodifiable({
        for (final name in _watchedVariables) name: _machine?.variables[name],
      });

  /// Add a watch for a valid variable identifier.
  bool addVariableWatch(String name) {
    final normalized = name.trim();
    if (!RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(normalized)) {
      return false;
    }
    final changed = _watchedVariables.add(normalized);
    if (changed) notifyListeners();
    return changed;
  }

  void removeVariableWatch(String name) {
    if (_watchedVariables.remove(name)) notifyListeners();
  }

  /// Variable mutations made by the instruction at the selected history
  /// cursor. Empty at the initial checkpoint or when the instruction changed
  /// no variables. Values are derived from adjacent immutable VM snapshots.
  List<VariableChange> get currentVariableChanges {
    if (_historyCursor <= 0 || _historyCursor >= _history.length) {
      return const [];
    }
    final before = _history[_historyCursor - 1].machine.variables;
    final after = _history[_historyCursor].machine.variables;
    final names = {...before.keys, ...after.keys}.toList()..sort();
    return List.unmodifiable([
      for (final name in names)
        if (before[name] != after[name])
          VariableChange(
            name: name,
            previousValue: before[name],
            value: after[name],
          ),
    ]);
  }

  /// Active nested source contexts at the current VM instruction boundary.
  List<MachineExecutionFrame> get executionFrames =>
      _machine?.executionFrames ?? const [];


  /// A VM checkpoint at the most recently executed instruction boundary.
  MachineSnapshot? get runtimeSnapshot => _machine?.snapshot();

  static const _maxHistoryEntries = 250;
  final _history = <_WorkspaceCheckpoint>[];
  int _historyCursor = -1;
  int? _selectedTraceIndex;

  /// Trace event currently represented by the restored execution checkpoint.
  int? get selectedTraceIndex => _selectedTraceIndex;

  bool get canStepBack => !running && _historyCursor > 0;
  bool get canStepForward =>
      !running && _historyCursor >= 0 && _historyCursor < _history.length - 1;
  /// Whether execution can continue from the selected historical checkpoint.
  bool get canContinueFromHistory =>
      !running &&
      _machine != null &&
      _historyCursor >= 0 &&
      _historyCursor < _history.length - 1 &&
      _history[_historyCursor].machine.status == MachineStatus.paused;
  int get historyPosition => _historyCursor < 0 ? 0 : _historyCursor + 1;
  int get historyLength => _history.length;

  void _recordCheckpoint(AnyamMachine machine) {
    // An edit can invalidate the active VM while its async host loop is
    // unwinding. Never allow that obsolete machine to recreate history.
    if (!identical(_machine, machine)) return;
    if (_historyCursor < _history.length - 1) {
      _history.removeRange(_historyCursor + 1, _history.length);
    }
    _history.add(_WorkspaceCheckpoint(
      machine: machine.snapshot(),
      position: pos,
      heading: heading,
      lines: List.unmodifiable(lines),
      said: List.unmodifiable(said),
      state: Map.unmodifiable(state),
    ));
    if (_history.length > _maxHistoryEntries) {
      _history.removeAt(0);
    }
    _historyCursor = _history.length - 1;
    _selectedTraceIndex = machine.trace.isEmpty ? null : machine.trace.length - 1;
  }

  void _restoreCheckpoint(int index) {
    if (running || index < 0 || index >= _history.length) return;
    final machine = _machine;
    if (machine == null) return;
    final checkpoint = _history[index];
    machine.restore(checkpoint.machine);
    pos = checkpoint.position;
    heading = checkpoint.heading;
    lines
      ..clear()
      ..addAll(checkpoint.lines);
    said
      ..clear()
      ..addAll(checkpoint.said);
    state
      ..clear()
      ..addAll(checkpoint.state);
    // Keep the complete visit list visible while the selected checkpoint moves
    // backward and forward through it.
    final vmDiagnostic = checkpoint.machine.diagnostic;
    runtimeDiagnostic = vmDiagnostic == null
        ? null
        : RuntimeDiagnostic(
            code: vmDiagnostic.code,
            message: vmDiagnostic.message,
            blockId: vmDiagnostic.blockId,
            step: vmDiagnostic.step,
            instructionIndex: vmDiagnostic.instructionIndex,
            op: vmDiagnostic.op,
          );
    error = runtimeDiagnostic?.message;
    active = checkpoint.machine.trace.isEmpty
        ? null
        : checkpoint.machine.trace.last.blockId;
    final drawn = [
      for (final (a, b) in lines) ((a.dx, a.dy), (b.dx, b.dy))
    ];
    solved = checkpoint.machine.status == MachineStatus.completed &&
        (challenge?.matches(drawn) ?? false);
    _historyCursor = index;
    _selectedTraceIndex = checkpoint.machine.trace.isEmpty
        ? null
        : checkpoint.machine.trace.length - 1;
    notifyListeners();
  }

  /// Restore the checkpoint immediately after [traceIndex]'s instruction.
  ///
  /// The history is bounded, so an older trace event may no longer have a
  /// retained checkpoint. In that case the current state is left unchanged.
  void selectTraceEvent(int traceIndex) {
    if (running || traceIndex < 0 || traceIndex >= runtimeTrace.length) return;
    final checkpointIndex = _history.indexWhere(
      (checkpoint) => checkpoint.machine.trace.length == traceIndex + 1,
    );
    if (checkpointIndex >= 0) _restoreCheckpoint(checkpointIndex);
  }

  /// Restore the previous instruction boundary, including built-in turtle state.
  void stepBack() {
    if (canStepBack) _restoreCheckpoint(_historyCursor - 1);
  }

  /// Continue VM execution from the selected checkpoint, discarding its future.
  ///
  /// This keeps the restored machine/program counter and variable store rather
  /// than compiling or replaying the program. The new execution replaces the
  /// abandoned future checkpoints with a new branch.
  Future<void> continueFromHistory() async {
    if (!canContinueFromHistory) return;
    final machine = _machine!;
    _history.removeRange(_historyCursor + 1, _history.length);
    _stop = false;
    error = null;
    runtimeDiagnostic = null;
    solved = false;
    await _continueMachine(machine);
  }

  Future<void> _continueMachine(AnyamMachine machine) async {
    running = true;
    notifyListeners();
    var done = false;
    try {
      while (!_stop &&
          machine.status != MachineStatus.completed &&
          machine.status != MachineStatus.failed) {
        final traceLength = machine.trace.length;
        final status = machine.step();
        if (machine.trace.length > traceLength) {
          final event = machine.trace.last;
          active = event.blockId;
          runtimeTrace.add(RuntimeTraceEvent(
            step: event.step,
            blockId: event.blockId,
          ));
          notifyListeners();
        }
        _recordCheckpoint(machine);
        if (status == MachineStatus.paused) machine.resume();
        if (status == MachineStatus.completed) done = true;
        if (status == MachineStatus.failed) break;
        if (!_stop) {
          await Future.delayed(const Duration(milliseconds: 120));
        }
      }
      final vmDiagnostic = machine.diagnostic;
      if (vmDiagnostic != null) {
        runtimeDiagnostic = RuntimeDiagnostic(
          code: vmDiagnostic.code,
          message: vmDiagnostic.message,
          blockId: vmDiagnostic.blockId,
          step: vmDiagnostic.step,
        );
        error = vmDiagnostic.message;
      }
      final drawn = [
        for (final (a, b) in lines) ((a.dx, a.dy), (b.dx, b.dy))
      ];
      solved = done && (challenge?.matches(drawn) ?? false);
      if (solved && completed.add(challenge!.id)) _saveProgress();
    } catch (e) {
      error = 'Execution failed: $e';
    }
    running = false;
    active = null;
    notifyListeners();
  }

  /// Restore the next recorded instruction boundary without re-executing it.
  void stepForward() {
    if (canStepForward) _restoreCheckpoint(_historyCursor + 1);
  }

  Future<void> run() async {
    error = null;
    diagnostic = null;
    runtimeDiagnostic = null;
    runtimeTrace.clear();
    lines.clear();
    said.clear();
    state.clear();
    solved = false;
    pos = Offset.zero;
    heading = 0;
    _stop = false;
    _executionPaused = false;
    _singleStepBudget = null;
    _stepOverEndExclusive = null;
    _program = null;
    try {
      _program = registry.compile(blocks);
    } on CompileError catch (e) {
      error = e.message;
      diagnostic = e.diagnostic;
      notifyListeners();
      return;
    }
    _machine = null;
    await _execute(_program!.body);
  }
  Future<void> click() async {
    final machine = _machine;
    final body = [
      for (final h in _program?.handlers ?? const <EventHandler>[])
        if (h.event == 'clicked') ...h.body
    ];
    if (running || machine == null || body.isEmpty) return;
    runtimeTrace.clear();
    runtimeDiagnostic = null;
    error = null;
    _stop = false;
    _executionPaused = false;
    _singleStepBudget = null;
    _stepOverEndExclusive = null;
    await _execute(body, initialVariables: machine.variables);
  }
  Future<void> _execute(
    List<Stmt> body, {
    Map<String, num> initialVariables = const {},
  }) async {
    running = true;
    notifyListeners();
    var done = false;
    try {
      final machine = AnyamMachine(
        BytecodeCompiler().compile(body),
        this,
        ops: registry.ops,
      );
      machine.variables.addAll(initialVariables);
      _machine = machine;
      _history
        ..clear();
      _historyCursor = -1;
      _recordCheckpoint(machine);

      // The editor yields between VM instructions so stop requests, repainting,
      // and source-block highlighting remain responsive on the UI isolate.
      while (!_stop &&
          machine.status != MachineStatus.completed &&
          machine.status != MachineStatus.failed) {
        if (_executionPaused) {
          _executionGate ??= Completer<void>();
          await _executionGate!.future;
          _executionGate = null;
          if (_stop) break;
        }
        final nextPc = machine.programCounter;
        if (_stepOverEndExclusive != null && nextPc >= _stepOverEndExclusive!) {
          _executionPaused = true;
          _stepOverEndExclusive = null;
          notifyListeners();
          continue;
        }
        final previousVariables = Map<String, num>.of(machine.variables);
        final traceLength = machine.trace.length;
        final status = machine.step();
        if (machine.trace.length > traceLength) {
          final event = machine.trace.last;
          active = event.blockId;
          runtimeTrace.add(RuntimeTraceEvent(
            step: event.step,
            blockId: event.blockId,
            instructionIndex: event.pc,
            op: event.op,
          ));
          notifyListeners();
        }

        _recordCheckpoint(machine);
        if (status == MachineStatus.paused) machine.resume();
        if (status != MachineStatus.completed && status != MachineStatus.failed &&
            _hasMatchingVariableBreakpoint(previousVariables, machine.variables)) {
          _executionPaused = true;
          _singleStepBudget = null;
          _stepOverEndExclusive = null;
          notifyListeners();
        }
        if (status != MachineStatus.completed && status != MachineStatus.failed &&
            _hasMatchingVariableBreakpoint(previousVariables, machine.variables)) {
          _executionPaused = true;
          _singleStepBudget = null;
          _stepOverEndExclusive = null;
          notifyListeners();
        }
        if (_singleStepBudget != null && machine.trace.length > traceLength) {
          _singleStepBudget = _singleStepBudget! - 1;
          if (_singleStepBudget == 0) {
            _singleStepBudget = null;
            _executionPaused = true;
            notifyListeners();
          }
        }
        if (status == MachineStatus.completed) done = true;
        if (status == MachineStatus.failed) break;
        if (!_stop) {
          await Future.delayed(const Duration(milliseconds: 120));
        }
      }

      final diagnostic = machine.diagnostic;
      if (diagnostic != null) {
        runtimeDiagnostic = RuntimeDiagnostic(
          code: diagnostic.code,
          message: diagnostic.message,
          blockId: diagnostic.blockId,
          step: diagnostic.step,
          instructionIndex: diagnostic.instructionIndex,
          op: diagnostic.op,
        );
        error = diagnostic.message;
      }
      final drawn = [
        for (final (a, b) in lines) ((a.dx, a.dy), (b.dx, b.dy))
      ];
      solved = done && (challenge?.matches(drawn) ?? false);
      if (solved && completed.add(challenge!.id)) _saveProgress();
    } catch (e) {
      error = 'Execution failed: $e';
    }
    running = false;
    _executionPaused = false;
    _singleStepBudget = null;
    _stepOverEndExclusive = null;
    _executionGate = null;
    active = null;
    notifyListeners();
  }
}
,
    ).firstMatch(normalized);
    if (match == null) return false;
    final target = num.tryParse(match.group(3)!);
    if (target == null || !target.isFinite) return false;
    if (_variableBreakpoints.containsKey(normalized)) return false;
    _variableBreakpoints[normalized] = VariableBreakpoint(
      expression: normalized,
      name: match.group(1)!,
      operator: match.group(2)!,
      target: target,
    );
    notifyListeners();
    return true;
  }

  void removeVariableBreakpoint(String expression) {
    if (_variableBreakpoints.remove(expression) != null) notifyListeners();
  }

  bool _hasMatchingVariableBreakpoint(Map<String, num> previousValues,
      Map<String, num> currentValues) {
    for (final breakpoint in _variableBreakpoints.values) {
      final previous = previousValues[breakpoint.name];
      final current = currentValues[breakpoint.name];
      if (current != null && current != previous && breakpoint.matches(current)) {
        return true;
      }
    }
    return false;
  }

  final _watchedVariables = <String>{};

  /// Variable names selected for inspection, independent of timeline position.
  Set<String> get watchedVariables => Set.unmodifiable(_watchedVariables);

  /// Values are derived from the restored VM checkpoint, so Back/Forward and
  /// trace selection automatically update every watch without replaying code.
  Map<String, num?> get watchedValues => Map.unmodifiable({
        for (final name in _watchedVariables) name: _machine?.variables[name],
      });

  /// Add a watch for a valid variable identifier.
  bool addVariableWatch(String name) {
    final normalized = name.trim();
    if (!RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(normalized)) {
      return false;
    }
    final changed = _watchedVariables.add(normalized);
    if (changed) notifyListeners();
    return changed;
  }

  void removeVariableWatch(String name) {
    if (_watchedVariables.remove(name)) notifyListeners();
  }

  /// Variable mutations made by the instruction at the selected history
  /// cursor. Empty at the initial checkpoint or when the instruction changed
  /// no variables. Values are derived from adjacent immutable VM snapshots.
  List<VariableChange> get currentVariableChanges {
    if (_historyCursor <= 0 || _historyCursor >= _history.length) {
      return const [];
    }
    final before = _history[_historyCursor - 1].machine.variables;
    final after = _history[_historyCursor].machine.variables;
    final names = {...before.keys, ...after.keys}.toList()..sort();
    return List.unmodifiable([
      for (final name in names)
        if (before[name] != after[name])
          VariableChange(
            name: name,
            previousValue: before[name],
            value: after[name],
          ),
    ]);
  }

  /// Active nested source contexts at the current VM instruction boundary.
  List<MachineExecutionFrame> get executionFrames =>
      _machine?.executionFrames ?? const [];


  /// A VM checkpoint at the most recently executed instruction boundary.
  MachineSnapshot? get runtimeSnapshot => _machine?.snapshot();

  static const _maxHistoryEntries = 250;
  final _history = <_WorkspaceCheckpoint>[];
  int _historyCursor = -1;
  int? _selectedTraceIndex;

  /// Trace event currently represented by the restored execution checkpoint.
  int? get selectedTraceIndex => _selectedTraceIndex;

  bool get canStepBack => !running && _historyCursor > 0;
  bool get canStepForward =>
      !running && _historyCursor >= 0 && _historyCursor < _history.length - 1;
  /// Whether execution can continue from the selected historical checkpoint.
  bool get canContinueFromHistory =>
      !running &&
      _machine != null &&
      _historyCursor >= 0 &&
      _historyCursor < _history.length - 1 &&
      _history[_historyCursor].machine.status == MachineStatus.paused;
  int get historyPosition => _historyCursor < 0 ? 0 : _historyCursor + 1;
  int get historyLength => _history.length;

  void _recordCheckpoint(AnyamMachine machine) {
    // An edit can invalidate the active VM while its async host loop is
    // unwinding. Never allow that obsolete machine to recreate history.
    if (!identical(_machine, machine)) return;
    if (_historyCursor < _history.length - 1) {
      _history.removeRange(_historyCursor + 1, _history.length);
    }
    _history.add(_WorkspaceCheckpoint(
      machine: machine.snapshot(),
      position: pos,
      heading: heading,
      lines: List.unmodifiable(lines),
      said: List.unmodifiable(said),
      state: Map.unmodifiable(state),
    ));
    if (_history.length > _maxHistoryEntries) {
      _history.removeAt(0);
    }
    _historyCursor = _history.length - 1;
    _selectedTraceIndex = machine.trace.isEmpty ? null : machine.trace.length - 1;
  }

  void _restoreCheckpoint(int index) {
    if (running || index < 0 || index >= _history.length) return;
    final machine = _machine;
    if (machine == null) return;
    final checkpoint = _history[index];
    machine.restore(checkpoint.machine);
    pos = checkpoint.position;
    heading = checkpoint.heading;
    lines
      ..clear()
      ..addAll(checkpoint.lines);
    said
      ..clear()
      ..addAll(checkpoint.said);
    state
      ..clear()
      ..addAll(checkpoint.state);
    // Keep the complete visit list visible while the selected checkpoint moves
    // backward and forward through it.
    final vmDiagnostic = checkpoint.machine.diagnostic;
    runtimeDiagnostic = vmDiagnostic == null
        ? null
        : RuntimeDiagnostic(
            code: vmDiagnostic.code,
            message: vmDiagnostic.message,
            blockId: vmDiagnostic.blockId,
            step: vmDiagnostic.step,
            instructionIndex: vmDiagnostic.instructionIndex,
            op: vmDiagnostic.op,
          );
    error = runtimeDiagnostic?.message;
    active = checkpoint.machine.trace.isEmpty
        ? null
        : checkpoint.machine.trace.last.blockId;
    final drawn = [
      for (final (a, b) in lines) ((a.dx, a.dy), (b.dx, b.dy))
    ];
    solved = checkpoint.machine.status == MachineStatus.completed &&
        (challenge?.matches(drawn) ?? false);
    _historyCursor = index;
    _selectedTraceIndex = checkpoint.machine.trace.isEmpty
        ? null
        : checkpoint.machine.trace.length - 1;
    notifyListeners();
  }

  /// Restore the checkpoint immediately after [traceIndex]'s instruction.
  ///
  /// The history is bounded, so an older trace event may no longer have a
  /// retained checkpoint. In that case the current state is left unchanged.
  void selectTraceEvent(int traceIndex) {
    if (running || traceIndex < 0 || traceIndex >= runtimeTrace.length) return;
    final checkpointIndex = _history.indexWhere(
      (checkpoint) => checkpoint.machine.trace.length == traceIndex + 1,
    );
    if (checkpointIndex >= 0) _restoreCheckpoint(checkpointIndex);
  }

  /// Restore the previous instruction boundary, including built-in turtle state.
  void stepBack() {
    if (canStepBack) _restoreCheckpoint(_historyCursor - 1);
  }

  /// Continue VM execution from the selected checkpoint, discarding its future.
  ///
  /// This keeps the restored machine/program counter and variable store rather
  /// than compiling or replaying the program. The new execution replaces the
  /// abandoned future checkpoints with a new branch.
  Future<void> continueFromHistory() async {
    if (!canContinueFromHistory) return;
    final machine = _machine!;
    _history.removeRange(_historyCursor + 1, _history.length);
    _stop = false;
    error = null;
    runtimeDiagnostic = null;
    solved = false;
    await _continueMachine(machine);
  }

  Future<void> _continueMachine(AnyamMachine machine) async {
    running = true;
    notifyListeners();
    var done = false;
    try {
      while (!_stop &&
          machine.status != MachineStatus.completed &&
          machine.status != MachineStatus.failed) {
        final traceLength = machine.trace.length;
        final status = machine.step();
        if (machine.trace.length > traceLength) {
          final event = machine.trace.last;
          active = event.blockId;
          runtimeTrace.add(RuntimeTraceEvent(
            step: event.step,
            blockId: event.blockId,
          ));
          notifyListeners();
        }
        _recordCheckpoint(machine);
        if (status == MachineStatus.paused) machine.resume();
        if (status == MachineStatus.completed) done = true;
        if (status == MachineStatus.failed) break;
        if (!_stop) {
          await Future.delayed(const Duration(milliseconds: 120));
        }
      }
      final vmDiagnostic = machine.diagnostic;
      if (vmDiagnostic != null) {
        runtimeDiagnostic = RuntimeDiagnostic(
          code: vmDiagnostic.code,
          message: vmDiagnostic.message,
          blockId: vmDiagnostic.blockId,
          step: vmDiagnostic.step,
        );
        error = vmDiagnostic.message;
      }
      final drawn = [
        for (final (a, b) in lines) ((a.dx, a.dy), (b.dx, b.dy))
      ];
      solved = done && (challenge?.matches(drawn) ?? false);
      if (solved && completed.add(challenge!.id)) _saveProgress();
    } catch (e) {
      error = 'Execution failed: $e';
    }
    running = false;
    active = null;
    notifyListeners();
  }

  /// Restore the next recorded instruction boundary without re-executing it.
  void stepForward() {
    if (canStepForward) _restoreCheckpoint(_historyCursor + 1);
  }

  Future<void> run() async {
    error = null;
    diagnostic = null;
    runtimeDiagnostic = null;
    runtimeTrace.clear();
    lines.clear();
    said.clear();
    state.clear();
    solved = false;
    pos = Offset.zero;
    heading = 0;
    _stop = false;
    _executionPaused = false;
    _singleStepBudget = null;
    _stepOverEndExclusive = null;
    _program = null;
    try {
      _program = registry.compile(blocks);
    } on CompileError catch (e) {
      error = e.message;
      diagnostic = e.diagnostic;
      notifyListeners();
      return;
    }
    _machine = null;
    await _execute(_program!.body);
  }
  Future<void> click() async {
    final machine = _machine;
    final body = [
      for (final h in _program?.handlers ?? const <EventHandler>[])
        if (h.event == 'clicked') ...h.body
    ];
    if (running || machine == null || body.isEmpty) return;
    runtimeTrace.clear();
    runtimeDiagnostic = null;
    error = null;
    _stop = false;
    _executionPaused = false;
    _singleStepBudget = null;
    _stepOverEndExclusive = null;
    await _execute(body, initialVariables: machine.variables);
  }
  Future<void> _execute(
    List<Stmt> body, {
    Map<String, num> initialVariables = const {},
  }) async {
    running = true;
    notifyListeners();
    var done = false;
    try {
      final machine = AnyamMachine(
        BytecodeCompiler().compile(body),
        this,
        ops: registry.ops,
      );
      machine.variables.addAll(initialVariables);
      _machine = machine;
      _history
        ..clear();
      _historyCursor = -1;
      _recordCheckpoint(machine);

      // The editor yields between VM instructions so stop requests, repainting,
      // and source-block highlighting remain responsive on the UI isolate.
      while (!_stop &&
          machine.status != MachineStatus.completed &&
          machine.status != MachineStatus.failed) {
        if (_executionPaused) {
          _executionGate ??= Completer<void>();
          await _executionGate!.future;
          _executionGate = null;
          if (_stop) break;
        }
        final nextPc = machine.programCounter;
        if (_stepOverEndExclusive != null && nextPc >= _stepOverEndExclusive!) {
          _executionPaused = true;
          _stepOverEndExclusive = null;
          notifyListeners();
          continue;
        }
        final traceLength = machine.trace.length;
        final status = machine.step();
        if (machine.trace.length > traceLength) {
          final event = machine.trace.last;
          active = event.blockId;
          runtimeTrace.add(RuntimeTraceEvent(
            step: event.step,
            blockId: event.blockId,
            instructionIndex: event.pc,
            op: event.op,
          ));
          notifyListeners();
        }

        _recordCheckpoint(machine);
        if (status == MachineStatus.paused) machine.resume();
        if (_singleStepBudget != null && machine.trace.length > traceLength) {
          _singleStepBudget = _singleStepBudget! - 1;
          if (_singleStepBudget == 0) {
            _singleStepBudget = null;
            _executionPaused = true;
            notifyListeners();
          }
        }
        if (status == MachineStatus.completed) done = true;
        if (status == MachineStatus.failed) break;
        if (!_stop) {
          await Future.delayed(const Duration(milliseconds: 120));
        }
      }

      final diagnostic = machine.diagnostic;
      if (diagnostic != null) {
        runtimeDiagnostic = RuntimeDiagnostic(
          code: diagnostic.code,
          message: diagnostic.message,
          blockId: diagnostic.blockId,
          step: diagnostic.step,
          instructionIndex: diagnostic.instructionIndex,
          op: diagnostic.op,
        );
        error = diagnostic.message;
      }
      final drawn = [
        for (final (a, b) in lines) ((a.dx, a.dy), (b.dx, b.dy))
      ];
      solved = done && (challenge?.matches(drawn) ?? false);
      if (solved && completed.add(challenge!.id)) _saveProgress();
    } catch (e) {
      error = 'Execution failed: $e';
    }
    running = false;
    _executionPaused = false;
    _singleStepBudget = null;
    _stepOverEndExclusive = null;
    _executionGate = null;
    active = null;
    notifyListeners();
  }
}
