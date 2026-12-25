import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../state/workspace.dart';
import 'widgets/editor_panel.dart';
import 'widgets/output_panel.dart';
import 'widgets/palette.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ws = ref.watch(workspace);
    Widget action(IconData icon, String tip, VoidCallback run) =>
        IconButton(icon: Icon(icon), tooltip: tip, onPressed: run);
    return Scaffold(
      appBar: AppBar(title: const Text('Anyam'), actions: [
        action(Icons.undo, 'Undo', ws.undo),
        action(Icons.redo, 'Redo', ws.redo),
        action(Icons.save, 'Save', ws.save),
        action(Icons.folder_open, 'Open saved', ws.load),
        FilledButton(
            onPressed: ws.running ? ws.stop : ws.run,
            child: Text(ws.running ? 'Stop' : 'Start')),
        const SizedBox(width: 12),
      ]),
      body: LayoutBuilder(
        builder: (_, box) => Row(children: [
          const Palette(),
          Expanded(
            child: Flex(
              direction: box.maxWidth > 800 ? Axis.horizontal : Axis.vertical,
              children: const [
                Expanded(child: EditorPanel()),
                Expanded(child: OutputPanel()),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}
