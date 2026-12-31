import 'package:anyam_design_system/anyam_design_system.dart';
import 'package:material_ui/material_ui.dart';
import 'package:anyam_lessons/anyam_lessons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:anyam_core/anyam_core.dart';
import 'package:anyam_codegen/anyam_codegen.dart';
import 'package:anyam_editor/anyam_editor.dart';
import 'stage.dart';

class OutputPanel extends ConsumerWidget {
  const OutputPanel({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ws = ref.watch(workspace);
    String code;
    var lines = <String, Set<int>>{};
    try {
      final out = generateMapped(
        ws.registry.compile(ws.blocks),
        ws.language,
        ws.registry.ops,
      );
      code = out.code;
      lines = out.lines;
    } on CodegenException catch (e) {
      code = e.toString();
    } on CompileError catch (e) {
      code = e.message;
    }
    return Column(
      children: [
        Expanded(
          child: GestureDetector(
            key: const ValueKey('stage'),
            onTap: ws.click,
            child: CustomPaint(
              painter: Stage(ws),
              child: const SizedBox.expand(),
            ),
          ),
        ),
        if (ws.error != null) Text(ws.error!),
        if (ws.said.isNotEmpty) Text('Said: ${ws.said.last}'),
        if (ws.historyLength > 0)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  TextButton(
                    onPressed: ws.canStepBack ? ws.stepBack : null,
                    child: const Text('Back'),
                  ),
                  TextButton(
                    onPressed: ws.canStepForward ? ws.stepForward : null,
                    child: const Text('Forward'),
                  ),
                  TextButton(
                    onPressed:
                        ws.canContinueFromHistory
                            ? ws.continueFromHistory
                            : null,
                    child: const Text('Continue'),
                  ),
                  const SizedBox(width: 8),
                  Text('Step ${ws.historyPosition} / ${ws.historyLength}'),
                ],
              ),
            ),
          ),
        if (ws.variables.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Variables: ${ws.variables}'),
            ),
          ),
        DropdownButton<Challenge?>(
          value: ws.challenge,
          isExpanded: true, // long labels must not widen narrow panels
          items: [
            const DropdownMenuItem(value: null, child: Text('Free drawing')),
            for (final c in challenges)
              DropdownMenuItem(
                value: c,
                child: Text(
                  '${ws.completed.contains(c.id) ? '✓ ' : ''}${c.title} · ${c.level.name}',
                ),
              ),
          ],
          onChanged: ws.choose,
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                '${challenges.where((c) => ws.completed.contains(c.id)).length}'
                ' of ${challenges.length} solved',
              ),
            ),
            if (ws.challenge != null)
              TextButton(
                onPressed: ws.hintStep < ws.hints.length ? ws.nextHint : null,
                child: const Text('Hint'),
              ),
          ],
        ),
        if (ws.challenge != null) Text(ws.solved ? 'Solved!' : ws.hintText),
        SegmentedButton<String>(
          segments: [
            for (final l in [...targets.keys, 'IR'])
              ButtonSegment(value: l, label: Text(l)),
          ],
          selected: {ws.language},
          onSelectionChanged: (s) => ws.show(s.first),
        ),
        Expanded(
          child: Container(
            width: double.infinity,
            color: Colors.white,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: CodeView(code, highlighted: lines[ws.active] ?? const {}),
            ),
          ),
        ),
      ],
    );
  }
}
