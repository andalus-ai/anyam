import 'dart:ui' show Offset;

import 'package:anyam_core/anyam_core.dart';
import 'package:anyam_editor/anyam_editor.dart';
import 'package:flutter_test/flutter_test.dart';

BlockDef _moveDef() => BlockDef('move', 'Move', 'stack', 0xFF000000, const {
  'steps': '10',
}, (block, scope) => Move(block.id, scope.expr(block.values['steps']!)));

BlockDef _turnDef() => BlockDef('turn', 'Turn', 'stack', 0xFF000000, const {
  'degrees': '90',
}, (block, scope) => Turn(block.id, scope.expr(block.values['degrees']!)));

BlockDef _assignDef() => BlockDef(
  'assign',
  'Set',
  'stack',
  0xFF000000,
  const {'value': '7'},
  (block, scope) =>
      Assign(block.id, 'count', scope.expr(block.values['value']!), add: false),
);

// Inputs take a number or a variable name, so adding one needs its own block.
BlockDef _incrementDef() => BlockDef(
  'increment',
  'Increment',
  'stack',
  0xFF000000,
  const {},
  (block, scope) => Assign(block.id, 'count', NumLit(1), add: true),
);

BlockDef _repeatDef() => BlockDef(
  'repeat',
  'Repeat {count}',
  'cavity',
  0xFF000000,
  const {'count': '3'},
  (block, scope) => Repeat(
    block.id,
    scope.expr(block.values['count']!),
    scope.lower(block.slots['body']!),
  ),
  slots: const ['body'],
);

void main() {
  late Workspace workspace;

  setUp(() {
    final registry =
        BlockRegistry()
          ..register(_moveDef())
          ..register(_turnDef())
          ..register(_assignDef())
          ..register(_repeatDef())
          ..register(_incrementDef());
    workspace = Workspace(registry);
  });

  test('Back and Forward restore VM and built-in turtle state', () async {
    workspace.blocks = [
      Block('set-count', 'assign', const {'value': '7'}),
      Block('move-east', 'move', const {'steps': '12'}),
      Block('turn', 'turn', const {'degrees': '90'}),
    ];

    await workspace.run();

    expect(workspace.runtimeTrace, hasLength(3));
    expect(workspace.runtimeTrace.map((event) => event.instructionIndex), [
      0,
      1,
      2,
    ]);
    expect(workspace.runtimeTrace.map((event) => event.op), [
      BytecodeOp.assign,
      BytecodeOp.move,
      BytecodeOp.turn,
    ]);

    expect(workspace.historyLength, 4); // initial state + three instructions
    expect(workspace.historyPosition, 4);
    expect(workspace.variables['count'], 7);
    expect(workspace.pos.dx, closeTo(12, 0.000001));
    expect(workspace.pos.dy, closeTo(0, 0.000001));
    expect(workspace.heading, 90);
    expect(workspace.lines, hasLength(1));
    expect(workspace.canStepBack, isTrue);
    expect(workspace.canStepForward, isFalse);

    workspace.selectTraceEvent(1); // restore the checkpoint after move
    expect(workspace.selectedTraceIndex, 1);
    expect(workspace.pos.dx, closeTo(12, 0.000001));
    expect(workspace.heading, 0);
    expect(
      workspace.runtimeTrace,
      hasLength(3),
    ); // keep the full timeline selectable
    expect(workspace.runtimeTrace.last.blockId, 'turn');
    expect(workspace.canStepForward, isTrue);

    workspace.selectTraceEvent(2); // restore the checkpoint after turn
    expect(workspace.selectedTraceIndex, 2);
    expect(workspace.heading, 90);

    workspace.stepBack(); // undo turn
    expect(workspace.heading, 0);
    expect(workspace.pos.dx, closeTo(12, 0.000001));
    expect(workspace.variables['count'], 7);
    expect(workspace.canStepForward, isTrue);

    workspace.stepBack(); // undo move
    expect(workspace.pos, Offset.zero);
    expect(workspace.lines, isEmpty);
    expect(workspace.variables['count'], 7);

    workspace.stepBack(); // undo assignment
    expect(workspace.variables, isEmpty);
    expect(workspace.historyPosition, 1);
    expect(workspace.canStepBack, isFalse);

    workspace.stepForward();
    expect(workspace.variables['count'], 7);
    workspace.stepForward();
    expect(workspace.pos.dx, closeTo(12, 0.000001));
    workspace.stepForward();
    expect(workspace.heading, 90);
    expect(workspace.historyPosition, 4);
    expect(workspace.canStepForward, isFalse);
  });

  test('pause, step into, and step over control live execution', () async {
    workspace.blocks = [
      Block('move-east', 'move', const {'steps': '10'}),
      Block('move-east-again', 'move', const {'steps': '10'}),
      Block('turn', 'turn', const {'degrees': '90'}),
      Block('move-north', 'move', const {'steps': '5'}),
    ];

    final execution = workspace.run();
    workspace.pauseExecution();
    await Future<void>.delayed(const Duration(milliseconds: 160));

    expect(workspace.running, isTrue);
    expect(workspace.executionPaused, isTrue);
    expect(workspace.runtimeTrace, hasLength(1));
    expect(workspace.pos.dx, closeTo(10, 0.000001));

    workspace.stepOver();
    await Future<void>.delayed(const Duration(milliseconds: 160));
    expect(workspace.executionPaused, isTrue);
    expect(workspace.runtimeTrace, hasLength(2));
    expect(workspace.pos.dx, closeTo(20, 0.000001));

    workspace.stepInto();
    await Future<void>.delayed(const Duration(milliseconds: 160));
    expect(workspace.executionPaused, isTrue);
    expect(workspace.runtimeTrace, hasLength(3));
    expect(workspace.heading, 90);

    workspace.resumeExecution();
    await execution;
    expect(workspace.running, isFalse);
    expect(workspace.pos.dx, closeTo(20, 0.000001));
    expect(workspace.pos.dy, closeTo(5, 0.000001));
    expect(workspace.runtimeTrace, hasLength(4));
  });

  test('step over completes a structured repeat block', () async {
    workspace.blocks = [
      Block('before-repeat', 'move', const {'steps': '1'}),
      Block(
        'repeat-three',
        'repeat',
        const {'count': '3'},
        {
          'body': [
            Block('inside-repeat', 'move', const {'steps': '2'}),
          ],
        },
      ),
      Block('after-repeat', 'move', const {'steps': '10'}),
    ];

    final execution = workspace.run();
    workspace.pauseExecution();
    await Future<void>.delayed(const Duration(milliseconds: 160));
    expect(workspace.executionPaused, isTrue);
    expect(workspace.runtimeTrace.map((event) => event.blockId), [
      'before-repeat',
    ]);

    workspace.stepOver();
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    expect(workspace.executionPaused, isTrue);
    expect(workspace.runtimeTrace.map((event) => event.blockId), [
      'before-repeat',
      'repeat-three',
      'inside-repeat',
      'repeat-three',
      'inside-repeat',
      'repeat-three',
      'inside-repeat',
      'repeat-three',
    ]);
    expect(workspace.pos.dx, closeTo(7, 0.000001));

    workspace.resumeExecution();
    await execution;
    expect(workspace.pos.dx, closeTo(17, 0.000001));
    expect(workspace.runtimeTrace.last.blockId, 'after-repeat');
  });

  test('workspace exposes live nested frames and variables', () async {
    workspace.blocks = [
      Block(
        'repeat-context',
        'repeat',
        const {'count': '2'},
        {
          'body': [
            Block('set-count', 'assign', const {'value': '7'}),
            Block('move-inside', 'move', const {'steps': '1'}),
          ],
        },
      ),
    ];

    final execution = workspace.run();
    workspace.pauseExecution();
    await Future<void>.delayed(const Duration(milliseconds: 160));

    expect(workspace.executionFrames.map((frame) => frame.blockId), [
      'repeat-context',
      'set-count',
    ]);
    expect(workspace.executionFrames.first.kind, 'loop');
    expect(workspace.executionFrames.first.iteration, 1);

    workspace.stepInto();
    await Future<void>.delayed(const Duration(milliseconds: 160));
    expect(workspace.variables['count'], 7);
    expect(workspace.executionFrames.map((frame) => frame.blockId), [
      'repeat-context',
      'move-inside',
    ]);

    workspace.stop();
    await execution;
  });

  test(
    'variable watches follow restored checkpoints and validate names',
    () async {
      workspace.blocks = [
        Block('set-count', 'assign', const {'value': '7'}),
        Block('move-east', 'move', const {'steps': '2'}),
        Block('set-count-again', 'assign', const {'value': '3'}),
      ];

      expect(workspace.addVariableWatch(' count '), isTrue);
      expect(workspace.addVariableWatch('count'), isFalse);
      expect(workspace.addVariableWatch('not a name'), isFalse);
      expect(workspace.addVariableWatch('1count'), isFalse);
      expect(workspace.watchedVariables, {'count'});
      expect(workspace.watchedValues['count'], isNull);

      await workspace.run();
      expect(workspace.watchedValues['count'], 3);

      workspace.stepBack();
      expect(workspace.watchedValues['count'], 7);

      workspace.stepBack();
      expect(workspace.watchedValues['count'], 7);

      workspace.stepBack();
      expect(workspace.watchedValues['count'], isNull);

      workspace.stepForward();
      expect(workspace.watchedValues['count'], 7);
      workspace.stepForward();
      expect(workspace.watchedValues['count'], 7);
      workspace.stepForward();
      expect(workspace.watchedValues['count'], 3);

      workspace.removeVariableWatch('count');
      expect(workspace.watchedVariables, isEmpty);
      expect(workspace.watchedValues, isEmpty);
    },
  );

  test(
    'source breakpoints pause before a block and can be disabled or removed',
    () async {
      workspace.blocks = [
        Block('move-before-breakpoint', 'move', const {'steps': '10'}),
        Block('turn-at-breakpoint', 'turn', const {'degrees': '90'}),
      ];

      expect(workspace.addSourceBreakpoint('missing-block'), isFalse);
      expect(workspace.addSourceBreakpoint('turn-at-breakpoint'), isTrue);
      expect(workspace.addSourceBreakpoint('turn-at-breakpoint'), isFalse);
      expect(workspace.sourceBreakpoints.single.enabled, isTrue);

      final execution = workspace.run();
      await Future<void>.delayed(const Duration(milliseconds: 600));

      expect(workspace.running, isTrue);
      expect(workspace.executionPaused, isTrue);
      expect(workspace.runtimeTrace.map((event) => event.blockId), [
        'move-before-breakpoint',
      ]);
      expect(workspace.pos.dx, closeTo(10, 0.000001));
      expect(workspace.heading, 0);

      workspace.setSourceBreakpointEnabled('turn-at-breakpoint', false);
      expect(workspace.sourceBreakpoints.single.enabled, isFalse);
      workspace.resumeExecution();
      await execution;

      expect(workspace.runtimeTrace.map((event) => event.blockId), [
        'move-before-breakpoint',
        'turn-at-breakpoint',
      ]);
      expect(workspace.heading, 90);

      workspace.removeSourceBreakpoint('turn-at-breakpoint');
      expect(workspace.sourceBreakpoints, isEmpty);

      workspace.addSourceBreakpoint('move-before-breakpoint');
      workspace.blocks = [
        Block('replacement-block', 'move', const {'steps': '2'}),
      ];
      expect(workspace.sourceBreakpoints, isEmpty);
    },
  );

  test(
    'numeric conditional breakpoints pause only when a variable changes to a match',
    () async {
      workspace.blocks = [
        Block('initialize-count', 'assign', const {'value': '0'}),
        Block(
          'repeat-five',
          'repeat',
          const {'count': '5'},
          {
            'body': [
              Block('increment-count', 'increment', const {}),
              Block('move-after-increment', 'move', const {'steps': '1'}),
            ],
          },
        ),
      ];

      expect(workspace.addVariableBreakpoint(' count == 3 '), isTrue);
      expect(workspace.addVariableBreakpoint('count == 3'), isFalse);
      expect(workspace.addVariableBreakpoint('count >= 3; throw'), isFalse);
      expect(
        workspace.addVariableBreakpoint('count == double.infinity'),
        isFalse,
      );
      expect(workspace.variableBreakpoints.single.expression, 'count == 3');

      final execution = workspace.run();
      await Future<void>.delayed(const Duration(milliseconds: 1800));

      expect(workspace.running, isTrue);
      expect(workspace.executionPaused, isTrue);
      expect(workspace.variables['count'], 3);
      expect(workspace.runtimeTrace.last.blockId, 'increment-count');

      workspace.resumeExecution();
      await execution;
      expect(workspace.variables['count'], 5);
      expect(
        workspace.runtimeTrace.where(
          (event) => event.blockId == 'move-after-increment',
        ),
        hasLength(5),
      );

      workspace.removeVariableBreakpoint('count == 3');
      expect(workspace.variableBreakpoints, isEmpty);
    },
  );

  test(
    'variable changes are derived for the selected instruction boundary',
    () async {
      workspace.blocks = [
        Block('set-count', 'assign', const {'value': '7'}),
        Block('move-east', 'move', const {'steps': '2'}),
        Block('set-count-again', 'assign', const {'value': '3'}),
      ];

      await workspace.run();
      expect(workspace.currentVariableChanges, hasLength(1));
      expect(workspace.currentVariableChanges.single.name, 'count');
      expect(workspace.currentVariableChanges.single.previousValue, 7);
      expect(workspace.currentVariableChanges.single.value, 3);

      workspace.stepBack(); // movement did not change the variable
      expect(workspace.currentVariableChanges, isEmpty);

      workspace.stepBack(); // first assignment changed unset -> 7
      expect(workspace.currentVariableChanges, hasLength(1));
      expect(workspace.currentVariableChanges.single.previousValue, isNull);
      expect(workspace.currentVariableChanges.single.value, 7);

      workspace.stepBack(); // initial checkpoint has no incoming transition
      expect(workspace.currentVariableChanges, isEmpty);

      workspace.stepForward();
      expect(workspace.currentVariableChanges.single.value, 7);
      workspace.stepForward();
      expect(workspace.currentVariableChanges, isEmpty);
      workspace.stepForward();
      expect(workspace.currentVariableChanges.single.previousValue, 7);
      expect(workspace.currentVariableChanges.single.value, 3);
    },
  );

  test('a new run replaces the previous execution timeline', () async {
    workspace.blocks = [
      Block('move-east', 'move', const {'steps': '5'}),
    ];

    await workspace.run();
    expect(workspace.historyLength, 2);
    workspace.stepBack();
    expect(workspace.pos, Offset.zero);

    workspace.blocks = [
      Block('move-east-again', 'move', const {'steps': '9'}),
    ];
    await workspace.run();

    expect(workspace.historyLength, 2);
    expect(workspace.historyPosition, 2);
    expect(workspace.pos.dx, closeTo(9, 0.000001));
    expect(workspace.canStepBack, isTrue);
    expect(workspace.canStepForward, isFalse);
  });

  test('Continue branches from the selected checkpoint', () async {
    workspace.blocks = [
      Block('set-count', 'assign', const {'value': '7'}),
      Block('move-east', 'move', const {'steps': '12'}),
      Block('turn', 'turn', const {'degrees': '90'}),
    ];

    await workspace.run();
    expect(workspace.canContinueFromHistory, isFalse);

    workspace.stepBack();
    expect(workspace.historyPosition, 3);
    expect(workspace.heading, 0);
    expect(workspace.canContinueFromHistory, isTrue);

    await workspace.continueFromHistory();

    expect(workspace.heading, 90);
    expect(workspace.pos.dx, closeTo(12, 0.000001));
    expect(workspace.variables['count'], 7);
    expect(workspace.historyPosition, 4);
    expect(workspace.historyLength, 4);
    expect(workspace.canStepForward, isFalse);
    expect(workspace.canContinueFromHistory, isFalse);
  });

  test(
    'editing the program invalidates incompatible execution history',
    () async {
      workspace.blocks = [
        Block('move-east', 'move', const {'steps': '5'}),
        Block('turn', 'turn', const {'degrees': '90'}),
      ];

      await workspace.run();
      workspace.stepBack();
      expect(workspace.canStepForward, isTrue);
      expect(workspace.runtimeSnapshot, isNotNull);

      workspace.edit('move-east', 'steps', '20');

      expect(workspace.historyLength, 0);
      expect(workspace.historyPosition, 0);
      expect(workspace.canStepBack, isFalse);
      expect(workspace.canStepForward, isFalse);
      expect(workspace.canContinueFromHistory, isFalse);
      expect(workspace.runtimeSnapshot, isNull);
      expect(workspace.variables, isEmpty);
      expect(workspace.pos, Offset.zero);
      expect(workspace.heading, 0);
      expect(workspace.lines, isEmpty);
    },
  );

  test(
    'editing an unexecuted suffix preserves the safe history prefix',
    () async {
      workspace.blocks = [
        Block('move-east', 'move', const {'steps': '5'}),
        Block('turn', 'turn', const {'degrees': '90'}),
      ];

      await workspace.run();
      expect(workspace.historyLength, greaterThanOrEqualTo(3));

      workspace.edit('turn', 'degrees', '180');

      expect(workspace.historyLength, 2);
      expect(workspace.historyPosition, 2);
      expect(workspace.pos.dx, closeTo(5, 0.000001));
      expect(workspace.heading, 0);
      expect(workspace.canContinueFromHistory, isTrue);

      await workspace.continueFromHistory();

      expect(workspace.heading, 180);
      expect(workspace.pos.dx, closeTo(5, 0.000001));
      expect(workspace.runtimeTrace.map((event) => event.blockId), [
        'move-east',
        'turn',
      ]);
    },
  );

  test(
    'appending after a completed program rebases its final checkpoint',
    () async {
      workspace.blocks = [
        Block('move-east', 'move', const {'steps': '5'}),
      ];
      await workspace.run();
      expect(workspace.canContinueFromHistory, isFalse);

      workspace.blocks = [
        ...workspace.blocks,
        Block('turn-later', 'turn', const {'degrees': '90'}),
      ];

      expect(workspace.historyLength, greaterThan(1));
      expect(workspace.pos.dx, closeTo(5, 0.000001));
      expect(workspace.heading, 0);
      expect(workspace.canContinueFromHistory, isTrue);

      await workspace.continueFromHistory();

      expect(workspace.heading, 90);
      expect(workspace.pos.dx, closeTo(5, 0.000001));
      expect(workspace.runtimeTrace.last.blockId, 'turn-later');
    },
  );

  test('editing an active loop body falls back to full invalidation', () async {
    workspace.blocks = [
      Block(
        'repeat',
        'repeat',
        const {'count': '2'},
        {
          'body': [
            Block('inside', 'move', const {'steps': '1'}),
          ],
        },
      ),
    ];
    await workspace.run();
    workspace.selectTraceEvent(0); // checkpoint immediately inside the loop
    expect(workspace.executionFrames.first.kind, 'loop');

    workspace.edit('inside', 'steps', '2');

    expect(workspace.historyLength, 0);
    expect(workspace.runtimeSnapshot, isNull);
    expect(workspace.pos, Offset.zero);
  });

  test(
    'renaming source IDs preserves history and refreshes trace IDs',
    () async {
      workspace.blocks = [
        Block('old-move-id', 'move', const {'steps': '5'}),
      ];
      await workspace.run();
      final oldHistoryLength = workspace.historyLength;

      workspace.blocks = [
        Block('new-move-id', 'move', const {'steps': '5'}),
      ];

      expect(workspace.historyLength, oldHistoryLength);
      expect(workspace.pos.dx, closeTo(5, 0.000001));
      expect(workspace.runtimeTrace.single.blockId, 'new-move-id');
      expect(workspace.runtimeSnapshot?.trace.single.blockId, 'new-move-id');
    },
  );

  test('undo and redo edits also invalidate execution history', () async {
    workspace.blocks = [
      Block('move-east', 'move', const {'steps': '5'}),
    ];

    await workspace.run();
    workspace.edit('move-east', 'steps', '8');
    expect(workspace.historyLength, 0);

    workspace.undo();
    expect(workspace.blocks.single.values['steps'], '5');
    expect(workspace.historyLength, 0);
    expect(workspace.runtimeSnapshot, isNull);

    workspace.redo();
    expect(workspace.blocks.single.values['steps'], '8');
    expect(workspace.historyLength, 0);
    expect(workspace.runtimeSnapshot, isNull);
  });

  test('blocks cannot be mutated without going through the setter', () {
    workspace.blocks = [
      Block('move-east', 'move', const {'steps': '5'}),
    ];
    final view = workspace.blocks;

    expect(
      () => view.add(Block('turn', 'turn', const {})),
      throwsUnsupportedError,
    );
    expect(
      () => view[0] = Block('turn', 'turn', const {}),
      throwsUnsupportedError,
    );
    expect(workspace.blocks.single.id, 'move-east');
  });
}
