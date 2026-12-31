import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:anyam_editor/anyam_editor.dart';
import 'output_panel.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ws = ref.watch(workspace);
    Widget action(IconData icon, String tip, VoidCallback run) =>
        IconButton(icon: Icon(icon), tooltip: tip, onPressed: run);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Anyam'),
        actions: [
          action(Icons.undo, 'Undo', ws.undo),
          action(Icons.redo, 'Redo', ws.redo),
          action(Icons.save, 'Save', () => showSaveProject(context, ws)),
          action(
            Icons.folder_open,
            'Open saved',
            () => showOpenProject(context, ws),
          ),
          FilledButton(
            onPressed: ws.running ? ws.stop : ws.run,
            child: Text(ws.running ? 'Stop' : 'Start'),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: LayoutBuilder(
        builder:
            (_, box) => Row(
              children: [
                const Palette(),
                Expanded(
                  child: Flex(
                    direction:
                        box.maxWidth > 800 ? Axis.horizontal : Axis.vertical,
                    children: const [
                      Expanded(child: EditorPanel()),
                      Expanded(child: OutputPanel()),
                    ],
                  ),
                ),
              ],
            ),
      ),
    );
  }
}
