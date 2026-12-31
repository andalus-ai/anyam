import 'package:anyam_app/extensions.dart';
import 'package:anyam_codegen/anyam_codegen.dart';
import 'package:anyam_design_system/anyam_design_system.dart';
import 'package:anyam_app/home_page.dart';
import 'package:anyam_app/main.dart';
import 'package:anyam_editor/anyam_editor.dart';
import 'package:anyam_lessons/anyam_lessons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<Workspace> pump(WidgetTester t, Size size) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(AnyamApp(appRegistry()));
    return ProviderScope.containerOf(
      t.element(find.byType(HomePage)),
    ).read(workspace);
  }

  for (final size in const [Size(1200, 800), Size(420, 800)]) {
    testWidgets('lays out at $size', (t) async {
      final ws = await pump(t, size);
      ws.drop(ws.create('if'), index: 0);
      ws.plug(ws.create('compare'), ws.blocks.first.id, 'condition');
      await t.pumpAndSettle();
    });
  }

  testWidgets('drag snaps into the script or floats', (t) async {
    final ws = await pump(t, const Size(1200, 800));
    Future<void> drag(String label, Offset to) async {
      final g = await t.startGesture(t.getCenter(find.text(label)));
      await t.pump();
      await g.moveTo(to);
      await t.pump();
      await g.up();
      await t.pumpAndSettle();
    }

    await drag(
      'move',
      t.getCenter(find.byKey(const ValueKey('gap-null-body-0'))),
    );
    expect(ws.blocks.single.at, isNull);
    await drag('turn', const Offset(500, 500));
    expect(ws.blocks.last.at, isNotNull);
    expect(ws.registry.compile(ws.blocks).body, hasLength(1));
  });

  testWidgets('challenge is solved and loose stacks snap in', (t) async {
    final ws = await pump(t, const Size(1200, 800));
    ws.choose(challenges.first);
    ws.drop(ws.create('square'), index: 0);
    ws.edit(ws.blocks.first.id, 'size', '100');
    ws.float(ws.create('move'), 300, 300);
    ws.drop(ws.create('turn'), parent: ws.blocks.last.id, index: 1);
    expect(ws.blocks.last.slots['body'], hasLength(2));

    final run = ws.run();
    while (ws.running) {
      await t.pump(const Duration(milliseconds: 150));
    }
    await run;
    expect(ws.solved, isTrue);

    ws.drop(ws.blocks.last, index: 0);
    await t.pumpAndSettle();
    expect(ws.blocks.map((b) => b.type), ['move', 'turn', 'square']);
    expect(t.takeException(), isNull);
  });

  testWidgets('clicking the stage runs its script', (t) async {
    final ws = await pump(t, const Size(1200, 800));
    ws.float(ws.create('clicked'), 300, 300);
    ws.drop(ws.create('move'), parent: ws.blocks.last.id, index: 0);
    var finished = false;
    ws.run().then((_) => finished = true);
    while (!finished) {
      await t.pump(const Duration(milliseconds: 150));
    }
    expect(ws.lines, isEmpty);
    await t.tap(find.byKey(const ValueKey('stage')));
    while (ws.running) {
      await t.pump(const Duration(milliseconds: 150));
    }
    expect(ws.lines, hasLength(1));
    expect(
      generate(ws.registry.compile(ws.blocks), 'Python', ws.registry.ops),
      contains('turtle.onscreenclick(on_clicked)'),
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('running highlights the generated line', (t) async {
    final ws = await pump(t, const Size(1200, 800));
    ws.drop(ws.create('move'), index: 0);
    Set<int> lit() => t.widget<CodeView>(find.byType(CodeView)).highlighted;
    final run = ws.run();
    await t.pump();
    expect(lit(), isNotEmpty);
    while (ws.running) {
      await t.pump(const Duration(milliseconds: 150));
    }
    await run;
    await t.pump();
    expect(lit(), isEmpty);
  });

  testWidgets('solved challenges are remembered', (t) async {
    SharedPreferences.setMockInitialValues({});
    final ws = await pump(t, const Size(1200, 800));
    ws.choose(challenges.first);
    ws.drop(ws.create('square'), index: 0);
    ws.edit(ws.blocks.first.id, 'size', '100');
    final run = ws.run();
    while (ws.running) {
      await t.pump(const Duration(milliseconds: 150));
    }
    await run;
    await t.pump();
    final restarted = Workspace(appRegistry());
    await restarted.restoreProgress();
    expect(restarted.completed, {'square'});
    expect(t.takeException(), isNull);
  });

  testWidgets('hints appear one step at a time', (t) async {
    final ws = await pump(t, const Size(1200, 800));
    ws.choose(challenges.first);
    await t.pump();
    await t.tap(find.text('Hint'));
    await t.pump();
    expect(find.textContaining('Step 1 of 3'), findsOneWidget);
    expect(challenges.every((c) => challengeHints[c.id] != null), isTrue);
  });

  testWidgets('projects are saved by name, reopened and deleted', (t) async {
    SharedPreferences.setMockInitialValues({});
    final ws = await pump(t, const Size(1200, 800));
    ws.drop(ws.create('move'), index: 0);
    await t.pump();
    await t.tap(find.byTooltip('Save'));
    await t.pumpAndSettle();
    await t.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextFormField),
      ),
      'Square art',
    );
    await t.pump();
    await t.tap(find.widgetWithText(FilledButton, 'Save'));
    await t.pumpAndSettle();
    ws.remove(ws.blocks.first.id);
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Open saved'));
    await t.pumpAndSettle();
    await t.tap(find.text('Square art'));
    await t.pumpAndSettle();
    expect(ws.blocks.single.type, 'move');
    await ws.deleteProject('Square art');
    expect(await ws.projectNames(), isEmpty);
    expect(t.takeException(), isNull);
  });
}
