import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../state/workspace.dart';
import '../../core/language.dart';
import '../../core/codegen.dart';
import '../painters.dart';

class OutputPanel extends ConsumerWidget {
  const OutputPanel({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ws = ref.watch(workspace);
    String code;
    try {
      code = generate(registry.compile(ws.blocks), ws.language);
    } on CompileError catch (e) {
      code = e.message;
    }
    return Column(children: [
      Expanded(
          child: CustomPaint(painter: Stage(ws), child: const SizedBox.expand())),
      if (ws.error != null) Text(ws.error!),
      SegmentedButton<String>(
        segments: [
          for (final l in [...targets.keys, 'IR'])
            ButtonSegment(value: l, label: Text(l))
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
              child: SelectableText(code,
                  style: const TextStyle(fontFamily: 'monospace'))),
        ),
      ),
    ]);
  }
}
